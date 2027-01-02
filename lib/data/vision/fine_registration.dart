import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../core/geometry/point2d.dart';
import 'mat_scope.dart';
import 'pipeline_models.dart';
import 'pipeline_options.dart';

class RegistrationOutcome {
  const RegistrationOutcome({
    required this.alignedBaseline,
    required this.validRegistrationMask,
    required this.info,
  });

  final cv.Mat alignedBaseline;
  final cv.Mat validRegistrationMask;
  final RegistrationInfo info;
}

/// Bước 3: căn chỉnh tinh bằng CLAHE + ORB + Homography RANSAC (8 bậc tự do)
/// giữa ảnh TRƯỚC và SAU đã nắn phẳng để khử cả sai số cầm tay lẫn sai số góc,
/// dự phòng ECC khi ít đặc trưng góc cạnh.
class FineRegistration {
  const FineRegistration._();

  static RegistrationOutcome align({
    required cv.Mat baselineRectified,
    required cv.Mat afterRectified,
    required PipelineOptions options,
    required MatScope scope,
  }) {
    final w = afterRectified.cols;
    final h = afterRectified.rows;

    final local = MatScope();
    try {
      final baseGray =
          local.add(cv.cvtColor(baselineRectified, cv.COLOR_BGR2GRAY));
      final afterGray =
          local.add(cv.cvtColor(afterRectified, cv.COLOR_BGR2GRAY));

      // CLAHE cục bộ trước khi trích đặc trưng ORB giúp phân bố điểm đặc trưng
      // đều trên CẢ nửa tối bị bóng đổ lẫn nửa sáng.
      final clahe = local.add(
        cv.createCLAHE(clipLimit: 2.5, tileGridSize: (8, 8)),
      );
      final baseEq = local.add(clahe.apply(baseGray));
      final afterEq = local.add(clahe.apply(afterGray));

      final orbResult = _tryOrbHomography(
        srcGray: baseEq,
        dstGray: afterEq,
        srcColor: baselineRectified,
        width: w,
        height: h,
        options: options,
        scope: scope,
      );
      if (orbResult != null) return orbResult;

      final eccResult = _tryEccEuclidean(
        baseGray: baseEq,
        afterGray: afterEq,
        baselineBgr: baselineRectified,
        width: w,
        height: h,
        options: options,
        scope: scope,
      );
      if (eccResult != null) return eccResult;
    } finally {
      local.dispose();
    }

    final fullMask = scope.add(
      cv.Mat.fromScalar(h, w, cv.MatType.CV_8UC1, cv.Scalar.all(255)),
    );
    return RegistrationOutcome(
      alignedBaseline: baselineRectified,
      validRegistrationMask: fullMask,
      info: const RegistrationInfo(method: 'none', success: false),
    );
  }

  /// Cứu các ca ảnh SAU bị bóng đổ che khuất cạnh: khớp thẳng ảnh gốc SAU
  /// (`afterRawBgr`) về hệ toạ độ của ảnh TRƯỚC đã nắn phẳng (`baselineRectified`).
  ///
  /// Thu nhỏ ảnh đầu vào về cạnh dài ≤ 1400 px trước khi trích ORB + CLAHE rồi
  /// quy đổi Homography về hệ pixel gốc → nhanh hơn ~5× và đồng tỷ lệ hơn.
  static ({
    cv.Mat rectifiedAfter,
    cv.Mat validMask,
    List<Point2D> projectedCorners,
    int inliers,
  })? alignRawAfterToBaseline({
    required cv.Mat afterRawBgr,
    required cv.Mat baselineRectified,
    required PipelineOptions options,
    required MatScope scope,
  }) {
    final local = MatScope();
    try {
      final w = baselineRectified.cols;
      final h = baselineRectified.rows;

      final rawLong = math.max(afterRawBgr.cols, afterRawBgr.rows);
      final rawScale = rawLong > 1600 ? 1600.0 / rawLong : 1.0;
      final rawSmall = rawScale < 1.0
          ? local.add(
              cv.resize(
                afterRawBgr,
                (
                  (afterRawBgr.cols * rawScale).round(),
                  (afterRawBgr.rows * rawScale).round(),
                ),
                interpolation: cv.INTER_AREA,
              ),
            )
          : afterRawBgr;

      // Đồng bộ tỷ lệ `baselineRectified` (~1050 px, tương đương kích thước tờ
      // bia chiếm ~65% trong `rawSmall`) để ORB khớp ở tỷ lệ ~1:1 (nhiều inliers
      // gấp nhiều lần và nhanh hơn đáng kể).
      final baseLong = math.max(w, h);
      final baseScale = baseLong > 1050 ? 1050.0 / baseLong : 1.0;
      final baseSmall = baseScale < 1.0
          ? local.add(
              cv.resize(
                baselineRectified,
                ((w * baseScale).round(), (h * baseScale).round()),
                interpolation: cv.INTER_AREA,
              ),
            )
          : baselineRectified;

      final rawGray = local.add(cv.cvtColor(rawSmall, cv.COLOR_BGR2GRAY));
      final baseGray = local.add(cv.cvtColor(baseSmall, cv.COLOR_BGR2GRAY));
      final clahe = local.add(
        cv.createCLAHE(clipLimit: 2.5, tileGridSize: (8, 8)),
      );
      final rawEq = local.add(clahe.apply(rawGray));
      final baseEq = local.add(clahe.apply(baseGray));

      final emptyMask = local.add(cv.Mat.empty());
      final orb = local.add(cv.ORB.create(nFeatures: options.orbFeatures));
      final (kpRaw, descRaw) = orb.detectAndCompute(rawEq, emptyMask);
      final (kpBase, descBase) = orb.detectAndCompute(baseEq, emptyMask);
      local.add(kpRaw);
      local.add(descRaw);
      local.add(kpBase);
      local.add(descBase);
      if (descRaw.isEmpty || descBase.isEmpty) return null;

      final matcher = local.add(cv.BFMatcher.create(type: cv.NORM_HAMMING));
      final knn = local.add(matcher.knnMatch(descRaw, descBase, 2));
      final srcPts = <cv.Point2f>[];
      final dstPts = <cv.Point2f>[];
      for (var i = 0; i < knn.length; i++) {
        final pair = knn[i];
        if (pair.length < 2) continue;
        if (pair[0].distance < options.orbRatioTest * pair[1].distance) {
          final pR = kpRaw[pair[0].queryIdx];
          final pB = kpBase[pair[0].trainIdx];
          // Quy ngược cả hai tập điểm về hệ toạ độ đầy đủ trước khi fit H.
          srcPts.add(cv.Point2f(pR.x / rawScale, pR.y / rawScale));
          dstPts.add(cv.Point2f(pB.x / baseScale, pB.y / baseScale));
        }
      }
      if (srcPts.length < 20) return null;

      final srcMat = _pointsTo2ChMat(srcPts, local);
      final dstMat = _pointsTo2ChMat(dstPts, local);
      final mask = local.add(cv.Mat.empty());
      final homography = local.add(
        cv.findHomography(
          srcMat,
          dstMat,
          method: cv.RANSAC,
          ransacReprojThreshold: 2.5,
          mask: mask,
        ),
      );
      if (homography.isEmpty || homography.rows != 3 || homography.cols != 3) {
        return null;
      }

      var inlierCount = 0;
      for (var r = 0; r < mask.rows; r++) {
        if (mask.atU8(r) != 0) inlierCount++;
      }
      if (inlierCount < 20) return null;

      final inv = _invert3x3(homography);
      if (inv == null) return null;
      final projected = _projectCornersFromList(inv, w.toDouble(), h.toDouble());
      if (!_isReasonableQuad(projected, afterRawBgr.cols, afterRawBgr.rows)) {
        return null;
      }

      final rectifiedAfter = scope.add(
        cv.warpPerspective(
          afterRawBgr,
          homography,
          (w, h),
          flags: cv.INTER_LINEAR,
          borderMode: cv.BORDER_CONSTANT,
        ),
      );
      final ones = local.add(
        cv.Mat.fromScalar(h, w, cv.MatType.CV_8UC1, cv.Scalar.all(255)),
      );
      final validMask = scope.add(
        cv.warpPerspective(
          ones,
          homography,
          (w, h),
          flags: cv.INTER_NEAREST,
          borderMode: cv.BORDER_CONSTANT,
        ),
      );
      return (
        rectifiedAfter: rectifiedAfter,
        validMask: validMask,
        projectedCorners: projected,
        inliers: inlierCount,
      );
    } on cv.CvException {
      return null;
    } finally {
      local.dispose();
    }
  }

  static RegistrationOutcome? _tryOrbHomography({
    required cv.Mat srcGray,
    required cv.Mat dstGray,
    required cv.Mat srcColor,
    required int width,
    required int height,
    required PipelineOptions options,
    required MatScope scope,
  }) {
    final local = MatScope();
    try {
      final emptyMask = local.add(cv.Mat.empty());
      final orb = local.add(cv.ORB.create(nFeatures: options.orbFeatures));
      final (kpB, descB) = orb.detectAndCompute(srcGray, emptyMask);
      final (kpA, descA) = orb.detectAndCompute(dstGray, emptyMask);
      local.add(kpB);
      local.add(descB);
      local.add(kpA);
      local.add(descA);

      if (descB.isEmpty || descA.isEmpty || kpB.length < 15 || kpA.length < 15) {
        return null;
      }

      final matcher = local.add(cv.BFMatcher.create(type: cv.NORM_HAMMING));
      final knn = local.add(matcher.knnMatch(descB, descA, 2));

      final srcPts = <cv.Point2f>[];
      final dstPts = <cv.Point2f>[];
      for (var i = 0; i < knn.length; i++) {
        final pair = knn[i];
        if (pair.length < 2) continue;
        final m = pair[0];
        final n = pair[1];
        if (m.distance < options.orbRatioTest * n.distance) {
          final pb = kpB[m.queryIdx];
          final pa = kpA[m.trainIdx];
          srcPts.add(cv.Point2f(pb.x, pb.y));
          dstPts.add(cv.Point2f(pa.x, pa.y));
        }
      }

      if (srcPts.length < options.minRegistrationInliers) return null;

      final srcMat = _pointsTo2ChMat(srcPts, local);
      final dstMat = _pointsTo2ChMat(dstPts, local);
      final mask = local.add(cv.Mat.empty());
      final homography = local.add(
        cv.findHomography(
          srcMat,
          dstMat,
          method: cv.RANSAC,
          ransacReprojThreshold: 2.0,
          mask: mask,
        ),
      );

      if (homography.isEmpty || homography.rows != 3 || homography.cols != 3) {
        return null;
      }

      var inlierCount = 0;
      for (var r = 0; r < mask.rows; r++) {
        if (mask.atU8(r) != 0) inlierCount++;
      }
      if (inlierCount < options.minRegistrationInliers) return null;

      final stats = _inspectHomography(homography, width, height, options);
      if (stats == null) return null;

      final warped = scope.add(
        cv.warpPerspective(
          srcColor,
          homography,
          (width, height),
          flags: cv.INTER_LINEAR,
          borderMode: cv.BORDER_CONSTANT,
        ),
      );
      final ones = local.add(
        cv.Mat.fromScalar(height, width, cv.MatType.CV_8UC1, cv.Scalar.all(255)),
      );
      final validMask = scope.add(
        cv.warpPerspective(
          ones,
          homography,
          (width, height),
          flags: cv.INTER_NEAREST,
          borderMode: cv.BORDER_CONSTANT,
        ),
      );

      return RegistrationOutcome(
        alignedBaseline: warped,
        validRegistrationMask: validMask,
        info: RegistrationInfo(
          method: 'orb',
          success: true,
          inliers: inlierCount,
          scale: stats.$1,
          rotationDeg: stats.$2,
          shiftPx: stats.$3,
        ),
      );
    } on cv.CvException {
      return null;
    } finally {
      local.dispose();
    }
  }

  static RegistrationOutcome? _tryEccEuclidean({
    required cv.Mat baseGray,
    required cv.Mat afterGray,
    required cv.Mat baselineBgr,
    required int width,
    required int height,
    required PipelineOptions options,
    required MatScope scope,
  }) {
    final local = MatScope();
    try {
      final longSide = width > height ? width : height;
      final s = longSide > 500 ? 500.0 / longSide : 1.0;
      final sw = (width * s).round();
      final sh = (height * s).round();
      final smallB = local.add(cv.resize(baseGray, (sw, sh)));
      final smallA = local.add(cv.resize(afterGray, (sw, sh)));
      final warp = local.add(cv.Mat.eye(2, 3, cv.MatType.CV_32FC1));

      final emptyMask = local.add(cv.Mat.empty());
      final (cc, _) = cv.findTransformECC(
        smallA,
        smallB,
        warp,
        cv.MOTION_EUCLIDEAN,
        (cv.TERM_COUNT + cv.TERM_EPS, 35, 1e-4),
        emptyMask,
        5,
      );
      if (cc < 0.6) return null;

      final fullWarp = local.add(warp.convertTo(cv.MatType.CV_64FC1));
      final a00 = fullWarp.at<double>(0, 0);
      final a01 = fullWarp.at<double>(0, 1);
      final tx = fullWarp.at<double>(0, 2) / s;
      final a10 = fullWarp.at<double>(1, 0);
      final a11 = fullWarp.at<double>(1, 1);
      final ty = fullWarp.at<double>(1, 2) / s;
      final m = local.add(
        cv.Mat.fromList(2, 3, cv.MatType.CV_64FC1, [a00, a01, tx, a10, a11, ty]),
      );

      final stats = _inspectAffine(m, width, height, options);
      if (stats == null) return null;

      final warped = scope.add(
        cv.warpAffine(
          baselineBgr,
          m,
          (width, height),
          flags: cv.INTER_LINEAR + cv.WARP_INVERSE_MAP,
          borderMode: cv.BORDER_CONSTANT,
        ),
      );
      final ones = local.add(
        cv.Mat.fromScalar(height, width, cv.MatType.CV_8UC1, cv.Scalar.all(255)),
      );
      final validMask = scope.add(
        cv.warpAffine(
          ones,
          m,
          (width, height),
          flags: cv.INTER_NEAREST + cv.WARP_INVERSE_MAP,
          borderMode: cv.BORDER_CONSTANT,
        ),
      );

      return RegistrationOutcome(
        alignedBaseline: warped,
        validRegistrationMask: validMask,
        info: RegistrationInfo(
          method: 'ecc',
          success: true,
          scale: stats.$1,
          rotationDeg: stats.$2,
          shiftPx: stats.$3,
        ),
      );
    } on cv.CvException {
      return null;
    } finally {
      local.dispose();
    }
  }

  static cv.Mat _pointsTo2ChMat(List<cv.Point2f> pts, MatScope scope) {
    final flat = Float32List(pts.length * 2);
    for (var i = 0; i < pts.length; i++) {
      flat[2 * i] = pts[i].x;
      flat[2 * i + 1] = pts[i].y;
    }
    return scope.add(cv.Mat.fromList(pts.length, 2, cv.MatType.CV_32FC1, flat));
  }

  static List<double>? _invert3x3(cv.Mat m) {
    final a = m.at<double>(0, 0), b = m.at<double>(0, 1), c = m.at<double>(0, 2);
    final d = m.at<double>(1, 0), e = m.at<double>(1, 1), f = m.at<double>(1, 2);
    final g = m.at<double>(2, 0), h = m.at<double>(2, 1), i = m.at<double>(2, 2);
    final c00 = e * i - f * h;
    final c01 = -(d * i - f * g);
    final c02 = d * h - e * g;
    final det = a * c00 + b * c01 + c * c02;
    if (det.abs() < 1e-12) return null;
    final inv = 1.0 / det;
    return [
      c00 * inv,
      (-(b * i - c * h)) * inv,
      (b * f - c * e) * inv,
      c01 * inv,
      (a * i - c * g) * inv,
      (-(a * f - c * d)) * inv,
      c02 * inv,
      (-(a * h - b * g)) * inv,
      (a * e - b * d) * inv,
    ];
  }

  static List<Point2D> _projectCorners(cv.Mat h3x3, double w, double h) =>
      _projectCornersFromList(
        [
          for (var r = 0; r < 3; r++)
            for (var c = 0; c < 3; c++) h3x3.at<double>(r, c),
        ],
        w,
        h,
      );

  static List<Point2D> _projectCornersFromList(
    List<double> m,
    double w,
    double h,
  ) {
    return [
      for (final (x, y) in [(0.0, 0.0), (w, 0.0), (w, h), (0.0, h)])
        () {
          final den = m[6] * x + m[7] * y + m[8];
          return Point2D(
            (m[0] * x + m[1] * y + m[2]) / den,
            (m[3] * x + m[4] * y + m[5]) / den,
          );
        }(),
    ];
  }

  static bool _isReasonableQuad(List<Point2D> q, int imgW, int imgH) {
    double cross(Point2D a, Point2D b, Point2D c) =>
        (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x);
    final s0 = cross(q[0], q[1], q[2]);
    final s1 = cross(q[1], q[2], q[3]);
    final s2 = cross(q[2], q[3], q[0]);
    final s3 = cross(q[3], q[0], q[1]);
    final convex = (s0 > 0 && s1 > 0 && s2 > 0 && s3 > 0) ||
        (s0 < 0 && s1 < 0 && s2 < 0 && s3 < 0);
    if (!convex) return false;
    for (final p in q) {
      if (!p.x.isFinite || !p.y.isFinite) return false;
      if (p.x < -imgW * 0.25 ||
          p.x > imgW * 1.25 ||
          p.y < -imgH * 0.25 ||
          p.y > imgH * 1.25) {
        return false;
      }
    }
    return true;
  }

  static (double, double, double)? _inspectHomography(
    cv.Mat h3x3,
    int width,
    int height,
    PipelineOptions options,
  ) {
    final projected = _projectCorners(h3x3, width.toDouble(), height.toDouble());
    if (!_isReasonableQuad(projected, width, height)) return null;

    final topW = projected[0].distanceTo(projected[1]);
    final leftH = projected[0].distanceTo(projected[3]);
    final scaleX = topW / width;
    final scaleY = leftH / height;
    final scale = (scaleX + scaleY) / 2;
    final rotDeg = math.atan2(
          projected[1].y - projected[0].y,
          projected[1].x - projected[0].x,
        ) *
        180.0 /
        math.pi;

    final m20 = h3x3.at<double>(2, 0);
    final m21 = h3x3.at<double>(2, 1);
    final m22 = h3x3.at<double>(2, 2);
    final cx = width / 2.0;
    final cy = height / 2.0;
    final den = m20 * cx + m21 * cy + m22;
    if (den.abs() < 1e-6) return null;
    final px = (h3x3.at<double>(0, 0) * cx +
            h3x3.at<double>(0, 1) * cy +
            h3x3.at<double>(0, 2)) /
        den;
    final py = (h3x3.at<double>(1, 0) * cx +
            h3x3.at<double>(1, 1) * cy +
            h3x3.at<double>(1, 2)) /
        den;
    final dx = px - cx;
    final dy = py - cy;
    final shift = math.sqrt(dx * dx + dy * dy);

    if ((scaleX - 1).abs() > options.maxRegistrationScaleDeviation ||
        (scaleY - 1).abs() > options.maxRegistrationScaleDeviation) {
      return null;
    }
    if (rotDeg.abs() > options.maxRegistrationRotationDeg) return null;
    if (shift > math.max(width, height) * options.maxRegistrationShiftFraction) {
      return null;
    }
    return (scale, rotDeg, shift);
  }

  static (double, double, double)? _inspectAffine(
    cv.Mat m,
    int width,
    int height,
    PipelineOptions options,
  ) {
    final a = m.at<double>(0, 0);
    final b = m.at<double>(0, 1);
    final tx = m.at<double>(0, 2);
    final c = m.at<double>(1, 0);
    final d = m.at<double>(1, 1);
    final ty = m.at<double>(1, 2);

    final scale = math.sqrt(a * a + c * c);
    if (!scale.isFinite ||
        (scale - 1.0).abs() > options.maxRegistrationScaleDeviation) {
      return null;
    }
    if (a * d - b * c <= 0) return null;
    final rotDeg = math.atan2(c, a) * 180.0 / math.pi;
    if (rotDeg.abs() > options.maxRegistrationRotationDeg) return null;

    final cx = width / 2.0;
    final cy = height / 2.0;
    final dx = (a * cx + b * cy + tx) - cx;
    final dy = (c * cx + d * cy + ty) - cy;
    final shift = math.sqrt(dx * dx + dy * dy);
    if (shift > math.max(width, height) * options.maxRegistrationShiftFraction) {
      return null;
    }
    return (scale, rotDeg, shift);
  }
}
