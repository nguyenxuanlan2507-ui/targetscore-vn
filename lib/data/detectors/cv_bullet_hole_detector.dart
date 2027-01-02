import 'dart:math' as math;

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../domain/detection/bullet_hole_detector.dart';
import '../../domain/detection/detection_models.dart';
import '../vision/mat_scope.dart';
import '../vision/vision_image_io.dart';

/// Cài đặt 1 của [BulletHoleDetector]: thị giác máy tính cổ điển (OpenCV) nâng cấp:
///  1. Ngưỡng thích nghi kháng ngoại lai theo thống kê nền.
///  2. Hình thái học gọn (không làm dính 2 lỗ gần nhau).
///  3. Mặt nạ riêng từng contour + tâm khối lượng trọng số cường độ (sub-pixel,
///     không bị nhiễu bởi lỗ lân cận nằm chung bounding box).
///  4. Phân tách 2 lỗ sát nhau (`close_holes`) bằng Distance Transform + kiểm tra
///     thung lũng (peak-valley) trong khi vẫn gắn cờ `SUSPECTED_OVERLAP` cho lỗ
///     chồng thật sự kèm hướng trục chính xác để HITL tách đúng phương.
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
      // 1. Ước lượng độ nhiễu nền bằng mean + k*std trên bản kẹp thấp (kháng outlier).
      final cap = (t.minDiffThreshold * 1.5).roundToDouble();
      final lowOnly = scope.add(
        cv.threshold(diff, cap, cap, cv.THRESH_TRUNC).$2,
      );
      final (mean, stddev) = cv.meanStdDev(lowOnly, mask: mask);
      final thresh = (mean.val1 + t.noiseSigmaFactor * stddev.val1)
          .clamp(t.minDiffThreshold, t.maxDiffThreshold);

      final (_, bin) = cv.threshold(diff, thresh, 255, cv.THRESH_BINARY);
      scope.add(bin);

      // 2. Hình thái học: Opening dập nhiễu hạt, Closing nhẹ (0.35*rPx) lấp tâm
      // lỗ mà KHÔNG bắc cầu nối dính 2 lỗ sát nhau.
      final rPx = (input.caliberMm / 2.0) * input.pxPerMm;
      final openK = math.max(3, ((rPx * 0.42).round() | 1));
      final closeK = math.max(3, ((rPx * 0.35).round() | 1));
      final kOpen = scope.add(
        cv.getStructuringElement(cv.MORPH_ELLIPSE, (openK, openK)),
      );
      final kClose = scope.add(
        cv.getStructuringElement(cv.MORPH_ELLIPSE, (closeK, closeK)),
      );
      final opened = scope.add(cv.morphologyEx(bin, cv.MORPH_OPEN, kOpen));
      final closed = scope.add(cv.morphologyEx(opened, cv.MORPH_CLOSE, kClose));
      cv.bitwiseAND(closed, mask, dst: closed);

      // 3. Phân tích từng thành phần (contour) trên mặt nạ tách biệt.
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

        // Lọc vết xước mỏng / bóng cạnh.
        final isSmallOrThin =
            areaMm2 < expectedAreaMm2 * 1.2 && circularity < t.minCircularity;
        if (isSmallOrThin || solidity < t.minSolidity) continue;

        // Vẽ MỘT contour duy nhất lên mặt nạ cục bộ để không bị lẫn lỗ lân cận
        // nằm chung hình chữ nhật bao (boundingRect).
        final rect = cv.boundingRect(cnt);
        final localScope = MatScope();
        try {
          final singleMask = localScope.add(
            cv.Mat.zeros(rect.height, rect.width, cv.MatType.CV_8UC1),
          );
          cv.drawContours(
            singleMask,
            contours,
            i,
            cv.Scalar.all(255),
            thickness: cv.FILLED,
            offset: cv.Point(-rect.x, -rect.y),
          );
          final diffPatch = localScope.add(diff.region(rect));

          // Tỷ lệ trục & hướng trục chính.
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
            final deg = w >= h ? rr.angle : rr.angle + 90.0;
            axisAngle = deg * math.pi / 180.0;
            rr.dispose();
          }

          final areaRatio = areaMm2 / expectedAreaMm2;
          final maybeMerged = areaRatio > 1.35 ||
              elongation > 1.35 ||
              solidity < t.overlapSolidity;

          // Kiểm tra Distance Transform để tách 2 lỗ sát nhau (có eo rõ) hoặc
          // lấy hướng trục tách chính xác cho lỗ chồng (keyhole).
          if (maybeMerged && rect.width >= 5 && rect.height >= 5) {
            final splitOutcome = _analyzeDistancePeaks(
              singleMask: singleMask,
              diffPatch: diffPatch,
              rectX: rect.x,
              rectY: rect.y,
              rPx: rPx,
              pxPerMm: input.pxPerMm,
              caliberMm: input.caliberMm,
              expectedAreaMm2: expectedAreaMm2,
              minAreaMm2: minAreaMm2,
              localScope: localScope,
            );
            if (splitOutcome.splitHoles != null) {
              results.addAll(splitOutcome.splitHoles!);
              continue;
            }
            if (splitOutcome.peakAxisAngleRad != null) {
              axisAngle = splitOutcome.peakAxisAngleRad;
              axisLengthMm = splitOutcome.peakDistanceMm;
            }
          }

          // Tâm khối lượng trọng số cường độ diff bên trong chính contour đó.
          final (cxPx, cyPx) = _weightedCentroid(
            singleMask: singleMask,
            diffPatch: diffPatch,
            rectX: rect.x,
            rectY: rect.y,
            localScope: localScope,
          );
          if (cxPx == null || cyPx == null) continue;

          final bigArea = areaRatio > t.maxSingleAreaFactor;
          final irregularOverlap = areaRatio > 1.25 &&
              (solidity < t.overlapSolidity || elongation > t.overlapElongation);
          final suspectedOverlap = bigArea || irregularOverlap;

          final estCount = suspectedOverlap
              ? math.max(2, areaRatio.round().clamp(2, 5))
              : 1;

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
        } finally {
          localScope.dispose();
        }
      }

      return results;
    } finally {
      scope.dispose();
    }
  }

  /// Tính tâm trọng số cường độ `diff` bên trong duy nhất `singleMask`.
  /// Kháng mép rách mảnh và không bị kéo lệch bởi lỗ lân cận.
  static (double?, double?) _weightedCentroid({
    required cv.Mat singleMask,
    required cv.Mat diffPatch,
    required int rectX,
    required int rectY,
    required MatScope localScope,
  }) {
    final maskedDiff = localScope.add(
      cv.Mat.zeros(singleMask.rows, singleMask.cols, cv.MatType.CV_8UC1),
    );
    diffPatch.copyTo(maskedDiff, mask: singleMask);
    final m = localScope.add(cv.moments(maskedDiff, binaryImage: false));
    if (m.m00 > 0) {
      return (rectX + m.m10 / m.m00, rectY + m.m01 / m.m00);
    }
    final mb = localScope.add(cv.moments(singleMask, binaryImage: true));
    if (mb.m00 <= 0) return (null, null);
    return (rectX + mb.m10 / mb.m00, rectY + mb.m01 / mb.m00);
  }

  /// Dùng Distance Transform (L2) trong vùng đơn contour để phân biệt:
  ///  * Hai lỗ **sát nhau** nhưng riêng biệt (khoảng cách đỉnh ≥ 0.90 × cỡ đạn
  ///    và có eo thắt rõ trên bản đồ khoảng cách) → tự tách thành 2 [DetectedHole].
  ///  * Hai lỗ **chồng lên nhau** thật sự (khoảng cách đỉnh < 0.90 × cỡ đạn) →
  ///    giữ làm 1 cụm `suspectedOverlap` nhưng trả về góc trục đỉnh-đến-đỉnh
  ///    chính xác cho công cụ "Tách làm 2 lỗ".
  static ({
    List<DetectedHole>? splitHoles,
    double? peakAxisAngleRad,
    double? peakDistanceMm,
  }) _analyzeDistancePeaks({
    required cv.Mat singleMask,
    required cv.Mat diffPatch,
    required int rectX,
    required int rectY,
    required double rPx,
    required double pxPerMm,
    required double caliberMm,
    required double expectedAreaMm2,
    required double minAreaMm2,
    required MatScope localScope,
  }) {
    final (dt, labels) = cv.distanceTransform(
      singleMask,
      cv.DIST_L2,
      cv.DIST_MASK_5,
      cv.DIST_LABEL_CCOMP,
    );
    localScope.add(dt);
    localScope.add(labels);

    final h = dt.rows;
    final w = dt.cols;
    // Tìm các cực đại cục bộ trên bản đồ khoảng cách (lọc nhiễu với bán kính NMS).
    final nmsR = math.max(2, (rPx * 0.60).round());
    final minPeak = math.max(2.0, rPx * 0.42);
    final rawPeaks = <(int x, int y, double val)>[];

      for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        final v = dt.atF32(y, i1: x);
        if (v < minPeak) continue;
        var isLocalMax = true;
        for (var dy = -1; dy <= 1 && isLocalMax; dy++) {
          for (var dx = -1; dx <= 1; dx++) {
            if (dx == 0 && dy == 0) continue;
            if (dt.atF32(y + dy, i1: x + dx) > v) {
              isLocalMax = false;
              break;
            }
          }
        }
        if (isLocalMax) rawPeaks.add((x, y, v));
      }
    }
    if (rawPeaks.length < 2) {
      return (splitHoles: null, peakAxisAngleRad: null, peakDistanceMm: null);
    }

    rawPeaks.sort((a, b) => b.$3.compareTo(a.$3));
    final peaks = <(int x, int y, double val)>[];
    for (final p in rawPeaks) {
      final tooClose = peaks.any(
        (q) => _hypot(p.$1 - q.$1, p.$2 - q.$2) < nmsR,
      );
      if (!tooClose) {
        peaks.add(p);
        if (peaks.length >= 4) break;
      }
    }
    if (peaks.length < 2) {
      return (splitHoles: null, peakAxisAngleRad: null, peakDistanceMm: null);
    }

    final p1 = peaks[0];
    final p2 = peaks[1];
    final peakDistPx = _hypot(p2.$1 - p1.$1, p2.$2 - p1.$2);
    final peakDistMm = peakDistPx / pxPerMm;
    final axisRad = math.atan2(
      (p2.$2 - p1.$2).toDouble(),
      (p2.$1 - p1.$1).toDouble(),
    );

    // Nếu 2 đỉnh ở quá gần nhau (< 0.90 × cỡ đạn) → đây là lỗ chồng thật sự,
    // KHÔNG tự tách mà giữ nguyên để HITL duyệt kèm góc trục chính xác.
    if (peakDistMm < caliberMm * 0.90) {
      return (
        splitHoles: null,
        peakAxisAngleRad: axisRad,
        peakDistanceMm: peakDistMm,
      );
    }

    // Kiểm tra độ sâu eo thắt dọc đoạn thẳng nối p1 → p2 trên bản đồ DT.
    final steps = math.max(8, peakDistPx.round());
    var minAlong = double.infinity;
    for (var s = 1; s < steps; s++) {
      final t = s / steps;
      final sx = (p1.$1 + (p2.$1 - p1.$1) * t).round().clamp(0, w - 1);
      final sy = (p1.$2 + (p2.$2 - p1.$2) * t).round().clamp(0, h - 1);
      final v = dt.atF32(sy, i1: sx);
      if (v < minAlong) minAlong = v;
    }
    final weakerPeak = math.min(p1.$3, p2.$3);
    if (minAlong > weakerPeak * 0.78) {
      return (
        splitHoles: null,
        peakAxisAngleRad: axisRad,
        peakDistanceMm: peakDistMm,
      );
    }

    // Giữ lại các đỉnh hợp lệ tạo thành cụm tách (mỗi cặp cách >= 0.85 * caliber).
    final activePeaks = <(int x, int y, double val)>[p1, p2];
    for (var k = 2; k < peaks.length; k++) {
      final pk = peaks[k];
      final farFromAll = activePeaks.every(
        (q) => _hypot(pk.$1 - q.$1, pk.$2 - q.$2) / pxPerMm >= caliberMm * 0.85,
      );
      if (farFromAll) activePeaks.add(pk);
    }

    // Phân vùng Voronoi theo đỉnh gần nhất và tính tâm trọng số diff cho từng lỗ.
    final n = activePeaks.length;
    final sumW = List<double>.filled(n, 0);
    final sumX = List<double>.filled(n, 0);
    final sumY = List<double>.filled(n, 0);
    final pxCount = List<int>.filled(n, 0);

    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (singleMask.atU8(y, i1: x) == 0) continue;
        var bestK = 0;
        var bestD2 = double.infinity;
        for (var k = 0; k < n; k++) {
          final dx = x - activePeaks[k].$1;
          final dy = y - activePeaks[k].$2;
          final d2 = (dx * dx + dy * dy).toDouble();
          if (d2 < bestD2) {
            bestD2 = d2;
            bestK = k;
          }
        }
        final weight = math.max(1.0, diffPatch.atU8(y, i1: x).toDouble());
        sumW[bestK] += weight;
        sumX[bestK] += x * weight;
        sumY[bestK] += y * weight;
        pxCount[bestK]++;
      }
    }

    final px2PerMm2 = pxPerMm * pxPerMm;
    final split = <DetectedHole>[];
    for (var k = 0; k < n; k++) {
      final subAreaMm2 = pxCount[k] / px2PerMm2;
      if (subAreaMm2 < minAreaMm2 || sumW[k] <= 0) continue;
      final cx = rectX + sumX[k] / sumW[k];
      final cy = rectY + sumY[k] / sumW[k];
      final ratio = subAreaMm2 / expectedAreaMm2;
      final sizeScore = 1.0 - ((ratio - 1.0).abs() / 1.5).clamp(0.0, 0.7);
      split.add(
        DetectedHole(
          xPx: cx,
          yPx: cy,
          areaMm2: subAreaMm2,
          confidence: (0.55 * sizeScore + 0.35).clamp(0.35, 0.92),
          circularity: 0.85,
          solidity: 0.90,
          estimatedCount: 1,
          suspectedOverlap: false,
        ),
      );
    }

    if (split.length < 2) {
      return (
        splitHoles: null,
        peakAxisAngleRad: axisRad,
        peakDistanceMm: peakDistMm,
      );
    }
    return (
      splitHoles: split,
      peakAxisAngleRad: axisRad,
      peakDistanceMm: peakDistMm,
    );
  }

  static double _hypot(num dx, num dy) => math.sqrt(dx * dx + dy * dy);

  @override
  void dispose() {}
}
