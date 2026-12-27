import 'dart:math' as math;

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../domain/detection/bullet_hole_detector.dart';
import '../../domain/detection/detection_models.dart';
import '../vision/mat_scope.dart';
import '../vision/vision_image_io.dart';

/// Cài đặt 1 của [BulletHoleDetector]: chạy thật ngay bằng thị giác máy tính
/// cổ điển (ngưỡng thích nghi theo thống kê nền + hình thái học + lọc hình học
/// theo cỡ đạn + phát hiện nghi vấn chồng lỗ).
class CvBulletHoleDetector implements BulletHoleDetector {
  const CvBulletHoleDetector();

  @override
  String get id => 'cv_classical_v1';

  @override
  String get displayName => 'Thị giác máy tính cổ điển (OpenCV)';

  @override
  bool get requiresBaseline => true;

  @override
  Future<List<DetectedHole>> detect(DetectionInput input) async {
    final scope = MatScope();
    try {
      final diff = VisionImageIo.fromPlanar(input.diff, scope);
      final mask = VisionImageIo.fromPlanar(input.validMask, scope);

      final t = input.tuning;
      // 1. Ước lượng độ nhiễu nền bằng median + MAD (kháng outlier tốt hơn mean/std
      // vì lỗ đạn chiếm phần nhỏ diện tích). Ở đây dùng mean/std trên giá trị đã
      // kẹp thấp (truncated) để tránh lỗ đạn làm đội ngưỡng.
      final cap = (t.minDiffThreshold * 1.5).roundToDouble();
      final lowOnly = scope.add(
        cv.threshold(diff, cap, cap, cv.THRESH_TRUNC).$2,
      );
      final (mean, stddev) = cv.meanStdDev(lowOnly, mask: mask);
      final thresh = (mean.val1 + t.noiseSigmaFactor * stddev.val1)
          .clamp(t.minDiffThreshold, t.maxDiffThreshold);

      final (_, bin) = cv.threshold(diff, thresh, 255, cv.THRESH_BINARY);
      scope.add(bin);

      // 2. Hình thái học: Opening dập nhiễu hạt, Closing lấp tâm lỗ.
      final rPx = (input.caliberMm / 2.0) * input.pxPerMm;
      final openK = math.max(3, ((rPx * 0.45).round() | 1));
      final closeK = math.max(3, ((rPx * 0.55).round() | 1));
      final kOpen = scope.add(
        cv.getStructuringElement(cv.MORPH_ELLIPSE, (openK, openK)),
      );
      final kClose = scope.add(
        cv.getStructuringElement(cv.MORPH_ELLIPSE, (closeK, closeK)),
      );
      final opened = scope.add(cv.morphologyEx(bin, cv.MORPH_OPEN, kOpen));
      final closed = scope.add(cv.morphologyEx(opened, cv.MORPH_CLOSE, kClose));
      cv.bitwiseAND(closed, mask, dst: closed);

      // 3. Phân tích từng thành phần (contour) theo kích thước vật lý & hình dạng.
      final (contours, hierarchy) = cv.findContours(
        closed,
        cv.RETR_EXTERNAL,
        cv.CHAIN_APPROX_SIMPLE,
      );
      scope.add(contours);
      scope.add(hierarchy);

      final expectedAreaMm2 = math.pi * math.pow(input.caliberMm / 2.0, 2);
      final minAreaMm2 = expectedAreaMm2 * t.minAreaFactor;
      final maxAreaMm2 = expectedAreaMm2 * t.maxCandidateAreaFactor;
      final px2PerMm2 = input.pxPerMm * input.pxPerMm;

      final results = <DetectedHole>[];
      for (var i = 0; i < contours.length; i++) {
        final cnt = contours[i];
        final areaPx = cv.contourArea(cnt);
        final areaMm2 = areaPx / px2PerMm2;
        if (areaMm2 < minAreaMm2 || areaMm2 > maxAreaMm2) continue;

        final periPx = cv.arcLength(cnt, true);
        if (periPx <= 0) continue;
        final circularity =
            (4.0 * math.pi * areaPx / (periPx * periPx)).clamp(0.0, 1.0);

        final hullMat = scope.add(cv.convexHull(cnt, returnPoints: true));
        final hullVec = scope.add(cv.VecPoint.fromMat(hullMat));
        final hullAreaPx = cv.contourArea(hullVec);
        final solidity =
            hullAreaPx > 0 ? (areaPx / hullAreaPx).clamp(0.0, 1.0) : 0.0;

        // Lọc vết xước mỏng / bóng cạnh: quá dẹt và nhỏ thì bỏ.
        final isSmallOrThin =
            areaMm2 < expectedAreaMm2 * 1.2 && circularity < t.minCircularity;
        if (isSmallOrThin || solidity < t.minSolidity) continue;

        // Tâm khối lượng của vùng lỗ đạn (trung bình đỉnh contour nhanh & an toàn,
        // hoặc boundingRect — dùng moments trên ảnh nhị phân con để chính xác).
        final rect = cv.boundingRect(cnt);
        final patch = scope.add(closed.region(rect));
        final m = scope.add(cv.moments(patch, binaryImage: true));
        if (m.m00 <= 0) continue;
        final cxPx = rect.x + m.m10 / m.m00;
        final cyPx = rect.y + m.m01 / m.m00;

        // Tỷ lệ trục để nhận biết vết rách gộp / chồng lỗ.
        var elongation = 1.0;
        double? axisAngle;
        double? axisLengthMm;
        if (cnt.length >= 5) {
          final rr = cv.minAreaRect(cnt);
          final w = rr.size.width;
          final h = rr.size.height;
          final major = math.max(w, h);
          final minor = math.max(math.min(w, h), 1e-3);
          elongation = major / minor;
          axisLengthMm = major / input.pxPerMm;
          // Góc trục dài (radian, hệ ảnh).
          final deg = w >= h ? rr.angle : rr.angle + 90.0;
          axisAngle = deg * math.pi / 180.0;
          rr.dispose();
        }

        final areaRatio = areaMm2 / expectedAreaMm2;
        final bigArea = areaRatio > t.maxSingleAreaFactor;
        final irregularOverlap = areaRatio > 1.25 &&
            (solidity < t.overlapSolidity || elongation > t.overlapElongation);
        final suspectedOverlap = bigArea || irregularOverlap;

        final estCount = suspectedOverlap
            ? math.max(2, areaRatio.round().clamp(2, 5))
            : 1;

        // Độ tin cậy dựa trên độ gần kích thước chuẩn và độ tròn.
        final sizeScore =
            1.0 - ((areaRatio - 1.0).abs() / 1.5).clamp(0.0, 0.7);
        var conf = (0.55 * sizeScore + 0.45 * circularity).clamp(0.15, 0.99);
        if (suspectedOverlap) conf = math.min(conf, 0.55);

        results.add(
          DetectedHole(
            xPx: cxPx,
            yPx: cyPx,
            areaMm2: areaMm2,
            confidence: conf,
            circularity: circularity,
            solidity: solidity,
            estimatedCount: estCount,
            suspectedOverlap: suspectedOverlap,
            axisAngleRad: axisAngle,
            axisLengthMm: axisLengthMm,
          ),
        );
      }

      return results;
    } finally {
      scope.dispose();
    }
  }

  @override
  void dispose() {}
}
