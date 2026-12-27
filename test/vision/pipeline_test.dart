import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:targetscore_vn/core/error/app_failure.dart';
import 'package:targetscore_vn/core/geometry/point2d.dart';
import 'package:targetscore_vn/data/detectors/tflite_bullet_hole_detector.dart';
import 'package:targetscore_vn/data/templates/target_template_json.dart';
import 'package:targetscore_vn/data/vision/image_quality_checker.dart';
import 'package:targetscore_vn/data/vision/pipeline_models.dart';
import 'package:targetscore_vn/data/vision/target_vision_pipeline.dart';

/// Kiểm thử pipeline thật trên bộ ảnh giả lập sinh bởi
/// `tools/generate_synthetic_targets.py`.
void main() {
  final syntheticDir = Directory('tools/synthetic_out');
  final hasSynthetic = syntheticDir.existsSync() &&
      File('tools/synthetic_out/index.json').existsSync();

  group('TfliteBulletHoleDetector (không kèm model giả)', () {
    test('không có đường dẫn model → báo ModelNotAvailableFailure tiếng Việt',
        () async {
      final d = TfliteBulletHoleDetector(modelPath: null);
      expect(d.requiresBaseline, isFalse);
      // Không cần ảnh thật vì fail ngay khi nạp model.
      await expectLater(
        TargetVisionPipeline.process(
          VisionRequest(
            baselineBytes: File('tools/synthetic_out/easy_00/baseline.jpg')
                .readAsBytesSync(),
            afterBytes: File('tools/synthetic_out/easy_00/after.jpg')
                .readAsBytesSync(),
            template: TargetTemplateJson.parse(
              File('assets/templates/concentric_default.json')
                  .readAsStringSync(),
            ),
            caliberMm: 5.56,
            declaredShots: 3,
            detector: const DetectorConfig(kind: DetectorKind.tflite),
          ),
        ),
        throwsA(isA<ModelNotAvailableFailure>()
            .having((e) => e.message, 'message', contains('.tflite'))),
      );
      d.dispose();
    }, skip: !hasSynthetic);

    test('giải mã tensor đầu ra YOLO + NMS (unit test thuật toán)', () {
      // Giả lập [1, 5, 3] với 3 anchor, ảnh 640x640, toạ độ chuẩn hoá 0..1.
      // Anchor 0 và 1 chồng nhau; anchor 2 có điểm thấp bị lọc.
      final out = <double>[
        // cx
        0.5, 0.505, 0.2,
        // cy
        0.5, 0.502, 0.2,
        // w
        0.04, 0.04, 0.04,
        // h
        0.04, 0.04, 0.04,
        // conf
        0.9, 0.7, 0.1,
      ];
      final decoded = TfliteBulletHoleDetector.decodeYoloOutput(
        output: out,
        shape: const [1, 5, 3],
        inputSize: 640,
        confidenceThreshold: 0.35,
        channelsFirst: true,
      );
      expect(decoded, hasLength(2));
      final kept = TfliteBulletHoleDetector.nonMaxSuppression(decoded, 0.5);
      expect(kept, hasLength(1));
      expect(kept.first.confidence, 0.9);
      expect(kept.first.cx, closeTo(320, 1e-6));
    });
  });

  group('Pipeline 6 bước trên ảnh giả lập (CV fallback thật)', () {
    final template = TargetTemplateJson.parse(
      File('assets/templates/concentric_default.json').readAsStringSync(),
    );

    test('chạy toàn bộ các ca giả lập trong Isolate và đo Precision/Recall',
        () async {
      final index = jsonDecode(
        File('tools/synthetic_out/index.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final cases = (index['cases'] as List).cast<String>();
      expect(cases, isNotEmpty);

      var totalTp = 0;
      var totalFp = 0;
      var totalFn = 0;
      final errorsMm = <double>[];
      var overlapFlagged = 0;
      var overlapCases = 0;

      for (final name in cases) {
        final dir = 'tools/synthetic_out/$name';
        final truth = jsonDecode(File('$dir/truth.json').readAsStringSync())
            as Map<String, dynamic>;
        final truthHoles = (truth['holes'] as List).cast<Map<String, dynamic>>();
        final caliber = (truth['caliber_mm'] as num).toDouble();
        final declared = truth['declared_shots'] as int;
        final scenario = truth['scenario'] as String;

        final res = await TargetVisionPipeline.process(
          VisionRequest(
            baselineBytes: File('$dir/baseline.jpg').readAsBytesSync(),
            afterBytes: File('$dir/after.jpg').readAsBytesSync(),
            template: template,
            caliberMm: caliber,
            declaredShots: declared,
          ),
        );

        expect(res.detectorId, 'cv_classical_v1');
        expect(res.rectifiedAfterJpeg, isNotEmpty);

        // Nếu kịch bản có 2 lỗ chồng nhau thành 1 cụm, không tính cụm gộp đó là
        // miss nếu nó được gắn cờ SUSPECTED_OVERLAP (để HITL tách).
        final hasOverlapTruth =
            truthHoles.any((h) => h['group'] == 'overlap');
        if (hasOverlapTruth) {
          overlapCases++;
          if (res.holes.any((h) => h.isSuspectedOverlap)) {
            overlapFlagged++;
          }
        }

        // Ghép 1-1 tham lam trong bán kính khớp 5 mm.
        final usedPred = <int>{};
        var tp = 0;
        for (final gt in truthHoles) {
          final gx = (gt['x_mm'] as num).toDouble();
          final gy = (gt['y_mm'] as num).toDouble();
          var bestIdx = -1;
          var bestDist = 5.0;
          for (var i = 0; i < res.holes.length; i++) {
            if (usedPred.contains(i)) continue;
            final d = res.holes[i].center;
            final dist = (d.x - gx) * (d.x - gx) + (d.y - gy) * (d.y - gy);
            final euclid = dist == 0 ? 0.0 : mathSqrt(dist);
            if (euclid <= bestDist) {
              bestDist = euclid;
              bestIdx = i;
            }
          }
          if (bestIdx >= 0) {
            usedPred.add(bestIdx);
            tp++;
            errorsMm.add(bestDist);
          } else if (gt['group'] == 'overlap' &&
              res.holes.any((h) => h.isSuspectedOverlap)) {
            // Viên thứ 2 của cụm chồng được tính là đã phát hiện ở cụm overlap.
            tp++;
          }
        }
        final fp = res.holes.length - usedPred.length;
        final fn = truthHoles.length - tp;
        totalTp += tp;
        totalFp += fp;
        totalFn += fn;

        // Kiểm tra thêm: thời gian xử lý từng ca.
        // ignore: avoid_print
        print(
          '[$name] reg=${res.registration.method}(${res.registration.inliers}) '
          'tp=$tp/${truthHoles.length} fp=$fp fn=$fn '
          'overlap=${res.holes.where((h) => h.isSuspectedOverlap).length} '
          'time=${res.stageMillis}',
        );

        if (scenario == 'miss') {
          // Lỗ trượt nằm ngoài vòng 1 vẫn phải được phát hiện ở toạ độ đúng.
          expect(res.holes.any((h) => h.center.norm > 100), isTrue,
              reason: 'Kịch bản miss phải phát hiện được viên trượt ngoài vòng 1');
        }
      }

      final precision = totalTp / (totalTp + totalFp);
      final recall = totalTp / (totalTp + totalFn);
      final meanErr = errorsMm.isEmpty
          ? 0.0
          : errorsMm.reduce((a, b) => a + b) / errorsMm.length;
      // ignore: avoid_print
      print(
        'TỔNG KẾT: Precision=${(precision * 100).toStringAsFixed(1)}% '
        'Recall=${(recall * 100).toStringAsFixed(1)}% '
        'MeanErr=${meanErr.toStringAsFixed(2)}mm '
        'OverlapFlagged=$overlapFlagged/$overlapCases',
      );

      expect(precision, greaterThanOrEqualTo(0.85));
      expect(recall, greaterThanOrEqualTo(0.85));
      expect(meanErr, lessThan(2.5));
      if (overlapCases > 0) {
        expect(overlapFlagged, greaterThanOrEqualTo(1));
      }
    }, skip: !hasSynthetic, timeout: const Timeout(Duration(minutes: 3)));

    test('ảnh hỏng → ImageDecodeFailure; kiểm tra chất lượng ảnh', () async {
      await expectLater(
        TargetVisionPipeline.process(
          VisionRequest(
            baselineBytes: Uint8List.fromList([1, 2, 3]),
            afterBytes: Uint8List.fromList([1, 2, 3]),
            template: template,
            caliberMm: 5.56,
            declaredShots: 3,
          ),
        ),
        throwsA(isA<ImageDecodeFailure>()),
      );

      if (hasSynthetic) {
        final report = ImageQualityChecker.evaluate(
          File('tools/synthetic_out/easy_00/after.jpg').readAsBytesSync(),
        );
        expect(report.blurVariance, greaterThan(0));
      }
    });

    test('chế độ chỉnh 4 góc thủ công từ truth.json chạy sạch và khớp chính xác',
        () async {
      final truth = jsonDecode(
        File('tools/synthetic_out/hard_shadow_01/truth.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      List<Point2D> readCorners(String key) => [
            for (final p in (truth[key] as List))
              Point2D((p[0] as num).toDouble(), (p[1] as num).toDouble()),
          ];
      final res = await TargetVisionPipeline.process(
        VisionRequest(
          baselineBytes: File('tools/synthetic_out/hard_shadow_01/baseline.jpg')
              .readAsBytesSync(),
          afterBytes: File('tools/synthetic_out/hard_shadow_01/after.jpg')
              .readAsBytesSync(),
          template: template,
          caliberMm: (truth['caliber_mm'] as num).toDouble(),
          declaredShots: truth['declared_shots'] as int,
          baselineCorners: readCorners('sheet_corners_baseline_px'),
          afterCorners: readCorners('sheet_corners_after_px'),
        ),
      );
      expect(res.baselineCornerMethod, CornerMethod.manual);
      expect(res.afterCornerMethod, CornerMethod.manual);
      expect(res.holes, hasLength(5));
      expect(res.countCheck.isMatch, isTrue);
    }, skip: !hasSynthetic);
  });
}

double mathSqrt(double v) => v <= 0 ? 0 : _sqrt(v);
double _sqrt(double x) {
  var g = x;
  for (var i = 0; i < 20; i++) {
    g = 0.5 * (g + x / g);
  }
  return g;
}
