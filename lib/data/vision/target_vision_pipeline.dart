import 'dart:isolate';
import 'dart:math' as math;

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../core/error/app_failure.dart';
import '../../core/geometry/point2d.dart';
import '../../domain/detection/bullet_hole_detector.dart';
import '../../domain/detection/detection_models.dart';
import '../../domain/entities/bullet_hole.dart';
import '../../domain/entities/enums.dart';
import '../../domain/scoring/round_analyzer.dart';
import '../detectors/cv_bullet_hole_detector.dart';
import '../detectors/tflite_bullet_hole_detector.dart';
import 'corner_detector.dart';
import 'fine_registration.dart';
import 'illumination_diff.dart';
import 'mat_scope.dart';
import 'perspective_rectifier.dart';
import 'pipeline_models.dart';
import 'vision_image_io.dart';

/// Điều phối trọn vẹn 6 bước thị giác máy tính trong **Isolate riêng** để không
/// làm đơ giao diện và giải phóng toàn bộ bộ nhớ native ngay sau khi xong.
class TargetVisionPipeline {
  const TargetVisionPipeline._();

  /// Chạy toàn bộ pipeline trong Isolate nền; trả về [VisionResult] hoặc ném
  /// [AppFailure] với thông điệp tiếng Việt.
  static Future<VisionResult> process(VisionRequest request) async {
    final outcome = await Isolate.run(() => processSync(request));
    if (outcome.isSuccess) return outcome.result!;
    switch (outcome.errorCode) {
      case 'decode':
        throw ImageDecodeFailure(outcome.errorMessage!);
      case 'corners':
        throw CornersNotFoundFailure(
          outcome.errorMessage!,
          imageRole: outcome.errorImageRole,
        );
      case 'model':
        throw ModelNotAvailableFailure(outcome.errorMessage!);
      default:
        throw ProcessingFailure(outcome.errorMessage!);
    }
  }

  /// Phiên bản đồng bộ — gọi trực tiếp trong Isolate nền (hoặc test đồng bộ).
  static Future<VisionOutcome> processSync(VisionRequest request) async {
    final totalSw = Stopwatch()..start();
    final stepSw = Stopwatch();
    final millis = <String, int>{};
    final warnings = <VisionWarning>[];
    final scope = MatScope();
    BulletHoleDetector? detector;

    try {
      final opt = request.options;

      // Bước 0: Giải mã ảnh + thu nhỏ về kích thước an toàn RAM.
      stepSw.start();
      final baseImg = VisionImageIo.decode(
        request.baselineBytes,
        opt.maxInputSidePx,
        scope,
        roleLabel: 'TRƯỚC khi bắn',
      );
      final afterImg = VisionImageIo.decode(
        request.afterBytes,
        opt.maxInputSidePx,
        scope,
        roleLabel: 'SAU khi bắn',
      );
      millis['decode'] = stepSw.elapsedMilliseconds;

      // Bước 1: Phát hiện 4 góc bia (ưu tiên tay → ArUco → tứ giác lớn nhất).
      stepSw
        ..reset()
        ..start();
      final baseCornersScaled = request.baselineCorners != null
          ? DetectedCorners(
              [
                for (final p in request.baselineCorners!)
                  Point2D(p.x * baseImg.scale, p.y * baseImg.scale),
              ],
              CornerMethod.manual,
            )
          : CornerDetector.detect(
              bgr: baseImg.mat,
              template: request.template,
              options: opt,
              imageRole: 'before',
            );

      DetectedCorners? afterCornersScaled;
      CornersNotFoundFailure? afterCornersError;
      if (request.afterCorners != null) {
        afterCornersScaled = DetectedCorners(
          [
            for (final p in request.afterCorners!)
              Point2D(p.x * afterImg.scale, p.y * afterImg.scale),
          ],
          CornerMethod.manual,
        );
      } else {
        try {
          afterCornersScaled = CornerDetector.detect(
            bgr: afterImg.mat,
            template: request.template,
            options: opt,
            imageRole: 'after',
          );
        } on CornersNotFoundFailure catch (e) {
          // Chưa ném lỗi vội: thử cứu bằng khớp thẳng ORB từ ảnh SAU gốc sang
          // ảnh TRƯỚC đã nắn phẳng (hữu ích khi bóng đổ che góc bia SAU).
          afterCornersError = e;
        }
      }
      millis['corners'] = stepSw.elapsedMilliseconds;

      // Bước 2: Nắn phẳng phối cảnh (Homography).
      stepSw
        ..reset()
        ..start();
      final geometry = PerspectiveRectifier.planGeometry(request.template, opt);
      final baseRect = PerspectiveRectifier.rectify(
        srcBgr: baseImg.mat,
        cornersPx: baseCornersScaled.points,
        geometry: geometry,
        scope: scope,
      );
      cv.Mat? afterRect = afterCornersScaled == null
          ? null
          : PerspectiveRectifier.rectify(
              srcBgr: afterImg.mat,
              cornersPx: afterCornersScaled.points,
              geometry: geometry,
              scope: scope,
            );
      scope.release(baseImg.mat);
      millis['rectify'] = stepSw.elapsedMilliseconds;

      // Bước 3: Căn chỉnh tinh giữa ảnh TRƯỚC và ảnh SAU.
      stepSw
        ..reset()
        ..start();
      RegistrationOutcome? reg;
      if (afterRect != null) {
        reg = FineRegistration.align(
          baselineRectified: baseRect,
          afterRectified: afterRect,
          options: opt,
          scope: scope,
        );
      }
      // Nếu không tìm được góc ảnh SAU hoặc căn chỉnh giữa 2 ảnh đã nắn phẳng
      // thất bại, thử khớp thẳng ảnh gốc SAU về ảnh TRƯỚC đã nắn phẳng.
      if ((afterRect == null || !reg!.info.success) &&
          request.afterCorners == null) {
        final rescued = FineRegistration.alignRawAfterToBaseline(
          afterRawBgr: afterImg.mat,
          baselineRectified: baseRect,
          options: opt,
          scope: scope,
        );
        if (rescued != null) {
          if (afterRect != null) scope.release(afterRect);
          afterRect = rescued.rectifiedAfter;
          afterCornersScaled =
              DetectedCorners(rescued.projectedCorners, CornerMethod.quad);
          reg = RegistrationOutcome(
            alignedBaseline: baseRect,
            validRegistrationMask: rescued.validMask,
            info: RegistrationInfo(
              method: 'orb_raw',
              success: true,
              inliers: rescued.inliers,
            ),
          );
        }
      }
      if (afterRect == null || afterCornersScaled == null || reg == null) {
        throw afterCornersError ??
            const CornersNotFoundFailure(
              'Không tự nhận diện được 4 góc bia trên ảnh SAU khi bắn.',
              imageRole: 'after',
            );
      }
      scope.release(afterImg.mat);
      if (!reg.info.success) {
        warnings.add(
          const VisionWarning(
            'registration_fallback',
            'Không đủ đặc trưng để căn chỉnh tinh; kết quả dùng trực tiếp ảnh '
                'đã nắn phẳng (có thể lệch nhẹ nếu tay chụp rung).',
          ),
        );
      }
      millis['register'] = stepSw.elapsedMilliseconds;

      // Bước 4: Chuẩn hoá chiếu sáng cục bộ & tạo ảnh hiệu có mặt nạ.
      stepSw
        ..reset()
        ..start();
      final diffResult = IlluminationDiff.compute(
        baselineAlignedBgr: reg.alignedBaseline,
        afterRectifiedBgr: afterRect,
        registrationMask: reg.validRegistrationMask,
        pxPerMm: geometry.pxPerMm,
        options: opt,
        scope: scope,
      );
      millis['normalize'] = stepSw.elapsedMilliseconds;

      // Bước 5: Phân đoạn & chạy qua giao diện BulletHoleDetector.
      stepSw
        ..reset()
        ..start();
      detector = _createDetector(request.detector);
      final detectionInput = DetectionInput(
        after: VisionImageIo.toPlanar(afterRect),
        baselineAligned: VisionImageIo.toPlanar(reg.alignedBaseline),
        diff: VisionImageIo.toPlanar(diffResult.diffGray),
        validMask: VisionImageIo.toPlanar(diffResult.validMask),
        pxPerMm: geometry.pxPerMm,
        caliberMm: request.caliberMm,
        tuning: request.detector.tuning,
      );
      final rawHoles = await detector.detect(detectionInput);
      millis['detect'] = stepSw.elapsedMilliseconds;

      // Bước 6: Quy đổi toạ độ mm + đối chiếu lỗ cũ loạt trước + bất thường quân sự.
      final holes = <BulletHole>[];
      var estimatedShots = 0;
      var suppressedOldEdgeNoise = 0;
      final expectedAreaMm2 = math.pi * math.pow(request.caliberMm / 2.0, 2);
      final oldMatchRadiusMm = request.caliberMm * 0.75;

      for (var i = 0; i < rawHoles.length; i++) {
        final d = rawHoles[i];
        final mm = geometry.pixelToTargetMm(d.xPx, d.yPx);

        // Lớp bảo vệ 2 (chống nhận nhầm lỗ cũ trong chuỗi 10 loạt):
        // Nếu ứng viên nằm trùng vị trí lỗ cũ của loạt trước:
        //  - Diện tích nhỏ (< 0.55 lần 1 lỗ) -> nhiễu mép giấy cũ bị rách nhẹ -> lọc bỏ.
        //  - Diện tích đáng kể -> giữ lại và gắn cờ `nearPreviousHole` để soi zoom xác nhận.
        var nearOld = false;
        for (final prev in request.previousHoles) {
          final dx = mm.x - prev.xMm;
          final dy = mm.y - prev.yMm;
          if (math.sqrt(dx * dx + dy * dy) <= oldMatchRadiusMm) {
            nearOld = true;
            break;
          }
        }
        if (nearOld && d.areaMm2 < expectedAreaMm2 * 0.55) {
          suppressedOldEdgeNoise++;
          continue;
        }

        final flags = <HoleFlag>{
          if (d.suspectedOverlap) HoleFlag.suspectedOverlap,
          if (nearOld) HoleFlag.nearPreviousHole,
        };
        estimatedShots += d.estimatedCount;
        holes.add(
          BulletHole(
            id: 'auto_${holes.length + 1}',
            center: mm,
            confidence: nearOld ? math.min(d.confidence, 0.55) : d.confidence,
            source: HoleSource.auto,
            flags: flags,
            areaMm2: d.areaMm2,
            // Đảo dấu góc vì hệ ảnh y hướng xuống còn hệ toạ độ bia (mm) y hướng lên.
            axisAngleRad: d.axisAngleRad == null ? null : -d.axisAngleRad!,
            axisLengthMm: d.axisLengthMm,
          ),
        );
      }

      if (suppressedOldEdgeNoise > 0) {
        warnings.add(
          VisionWarning(
            'suppressed_old_hole_noise',
            'Đã tự lọc bỏ $suppressedOldEdgeNoise vết nhiễu nằm trùng vị trí lỗ cũ loạt trước.',
          ),
        );
      }
      if (holes.any((h) => h.isNearPreviousHole)) {
        warnings.add(
          const VisionWarning(
            'near_previous_hole',
            'Có lỗ mới nằm sát lỗ cũ (vàng). Hãy mở "Soi Zoom" so sánh ảnh Trước/Sau để xác nhận.',
          ),
        );
      }

      if (holes.any((h) => h.isSuspectedOverlap)) {
        warnings.add(
          const VisionWarning(
            'suspected_overlap',
            'Có vùng nghi vấn chồng lỗ (diện tích lớn hoặc thuôn bất thường). '
                'Chạm vào vùng màu vàng để "Tách làm 2 lỗ" nếu đúng.',
          ),
        );
      }

      final countCheck = ShotCountCheck(
        declared: request.declaredShots,
        detected: holes.length,
      );
      if (countCheck.status == ShotCountStatus.missing) {
        warnings.add(
          VisionWarning(
            'shot_count_missing',
            'Thiếu ${-countCheck.difference} lỗ (${holes.length}/${request.declaredShots}): '
                'nghi đạn trượt ra ngoài hoặc chồng lỗ.',
          ),
        );
      } else if (countCheck.status == ShotCountStatus.extra) {
        warnings.add(
          VisionWarning(
            'shot_count_extra',
            'Dư ${countCheck.difference} lỗ (${holes.length}/${request.declaredShots}): '
                'nghi bóng đổ gắt, rách giấy hoặc vật thể lạ.',
          ),
        );
      }

      // Đóng gói ảnh nắn phẳng để lưu & hiển thị trên UI.
      final afterJpeg = VisionImageIo.encodeJpeg(afterRect, opt.jpegQuality);
      final baseJpeg =
          VisionImageIo.encodeJpeg(reg.alignedBaseline, opt.jpegQuality);
      millis['total'] = totalSw.elapsedMilliseconds;

      return VisionOutcome.success(
        VisionResult(
          holes: holes,
          detectorId: detector.id,
          baselineCorners: [
            for (final p in baseCornersScaled.points)
              Point2D(p.x / baseImg.scale, p.y / baseImg.scale),
          ],
          afterCorners: [
            for (final p in afterCornersScaled.points)
              Point2D(p.x / afterImg.scale, p.y / afterImg.scale),
          ],
          baselineCornerMethod: baseCornersScaled.method,
          afterCornerMethod: afterCornersScaled.method,
          rectifiedAfterJpeg: afterJpeg,
          rectifiedBaselineJpeg: baseJpeg,
          rectifiedWidth: geometry.widthPx,
          rectifiedHeight: geometry.heightPx,
          pxPerMm: geometry.pxPerMm,
          registration: reg.info,
          warnings: warnings,
          stageMillis: millis,
          countCheck: countCheck,
          estimatedShotCount: estimatedShots,
        ),
      );
    } on ImageDecodeFailure catch (e) {
      return VisionOutcome.failure(errorCode: 'decode', errorMessage: e.message);
    } on CornersNotFoundFailure catch (e) {
      return VisionOutcome.failure(
        errorCode: 'corners',
        errorMessage: e.message,
        errorImageRole: e.imageRole,
      );
    } on ModelNotAvailableFailure catch (e) {
      return VisionOutcome.failure(errorCode: 'model', errorMessage: e.message);
    } on AppFailure catch (e) {
      return VisionOutcome.failure(
        errorCode: 'processing',
        errorMessage: e.message,
      );
    } catch (e) {
      return VisionOutcome.failure(
        errorCode: 'processing',
        errorMessage: 'Lỗi xử lý ảnh không mong muốn: $e',
      );
    } finally {
      detector?.dispose();
      scope.dispose();
    }
  }

  static BulletHoleDetector _createDetector(DetectorConfig cfg) {
    switch (cfg.kind) {
      case DetectorKind.cv:
        return const CvBulletHoleDetector();
      case DetectorKind.tflite:
        return TfliteBulletHoleDetector(
          modelPath: cfg.modelPath,
          confidenceThreshold: cfg.confidenceThreshold,
          iouThreshold: cfg.iouThreshold,
        );
    }
  }
}
