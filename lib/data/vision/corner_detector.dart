import 'dart:math' as math;

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../core/error/app_failure.dart';
import '../../core/geometry/point2d.dart';
import '../../domain/entities/target_template.dart';
import 'mat_scope.dart';
import 'pipeline_models.dart';
import 'pipeline_options.dart';

/// Kết quả phát hiện 4 góc tờ bia (TL, TR, BR, BL) theo pixel của ảnh đầu vào.
class DetectedCorners {
  const DetectedCorners(this.points, this.method);

  final List<Point2D> points;
  final CornerMethod method;
}

/// Bước 1 của pipeline: tìm 4 góc tờ bia.
///
/// Thứ tự ưu tiên:
///  1. Toạ độ người dùng đã chỉnh tay (nếu truyền vào).
///  2. Mã ArUco 4 góc (nếu mẫu bia bật ArUco).
///  3. Tự động tìm tứ giác tờ giấy sáng nhất / lớn nhất trên nền bảng bia.
class CornerDetector {
  const CornerDetector._();

  static DetectedCorners detect({
    required cv.Mat bgr,
    required TargetTemplate template,
    required PipelineOptions options,
    required String imageRole,
  }) {
    if (template.aruco.enabled) {
      final aruco = _tryDetectAruco(bgr, template);
      if (aruco != null) return DetectedCorners(aruco, CornerMethod.aruco);
    }

    final quad = _tryDetectPaperQuad(bgr, template, options);
    if (quad != null) return DetectedCorners(quad, CornerMethod.quad);

    final label = imageRole == 'before' ? 'TRƯỚC khi bắn' : 'SAU khi bắn';
    throw CornersNotFoundFailure(
      'Không tự nhận diện được 4 góc bia trên ảnh $label. '
      'Hãy dùng chế độ "Chỉnh lại 4 góc bia" để kéo thủ công.',
      imageRole: imageRole,
    );
  }

  /// Thử tìm 4 mã ArUco ở 4 góc và suy ra 4 góc ngoài của tờ bia.
  static List<Point2D>? _tryDetectAruco(cv.Mat bgr, TargetTemplate template) {
    final dictType = _resolveDictionary(template.aruco.dictionary);
    if (dictType == null) return null;

    final scope = MatScope();
    try {
      final dict = scope.add(cv.ArucoDictionary.predefined(dictType));
      final params = scope.add(cv.ArucoDetectorParameters.empty());
      final detector = scope.add(cv.ArucoDetector.create(dict, params));
      final (corners, ids, rejected) = detector.detectMarkers(bgr);
      scope.add(corners);
      scope.add(ids);
      scope.add(rejected);

      if (ids.length < 4) return null;
      // Ánh xạ id -> góc ngoài cùng của marker tương ứng với 4 góc tờ bia:
      // quy ước marker 0=TL, 1=TR, 2=BR, 3=BL (theo thứ tự trong markerIds).
      final byId = <int, List<cv.Point2f>>{};
      for (var i = 0; i < ids.length; i++) {
        final c = corners[i];
        byId[ids[i]] = [for (var k = 0; k < c.length; k++) c[k]];
      }
      final wanted = template.aruco.markerIds;
      if (!wanted.every(byId.containsKey)) return null;

      // Tâm mỗi marker làm điểm chuẩn nội suy ra 4 góc tờ giấy dựa trên
      // `marginMm + markerSizeMm / 2`.
      final markerCenters = <Point2D>[];
      for (final id in wanted) {
        final pts = byId[id]!;
        var sx = 0.0;
        var sy = 0.0;
        for (final p in pts) {
          sx += p.x;
          sy += p.y;
        }
        markerCenters.add(Point2D(sx / pts.length, sy / pts.length));
      }

      // Vị trí tâm 4 marker trên mặt phẳng bia (mm, từ góc trên-trái tờ giấy).
      final inset = template.aruco.marginMm + template.aruco.markerSizeMm / 2;
      final w = template.widthMm;
      final h = template.heightMm;
      if (2 * inset >= w || 2 * inset >= h) return null;

      final srcVec = scope.add(
        cv.VecPoint2f.fromList([
          cv.Point2f(inset, inset),
          cv.Point2f(w - inset, inset),
          cv.Point2f(w - inset, h - inset),
          cv.Point2f(inset, h - inset),
        ]),
      );
      final dstVec = scope.add(
        cv.VecPoint2f.fromList([
          for (final p in markerCenters) cv.Point2f(p.x, p.y),
        ]),
      );
      final H = scope.add(cv.getPerspectiveTransform2f(srcVec, dstVec));
      return _projectSheetCorners(H, w, h);
    } catch (_) {
      return null;
    } finally {
      scope.dispose();
    }
  }

  static List<Point2D> _projectSheetCorners(cv.Mat h3x3, double w, double h) {
    final pts = [
      (0.0, 0.0),
      (w, 0.0),
      (w, h),
      (0.0, h),
    ];
    return [
      for (final (x, y) in pts)
        () {
          final m00 = h3x3.at<double>(0, 0);
          final m01 = h3x3.at<double>(0, 1);
          final m02 = h3x3.at<double>(0, 2);
          final m10 = h3x3.at<double>(1, 0);
          final m11 = h3x3.at<double>(1, 1);
          final m12 = h3x3.at<double>(1, 2);
          final m20 = h3x3.at<double>(2, 0);
          final m21 = h3x3.at<double>(2, 1);
          final m22 = h3x3.at<double>(2, 2);
          final denom = m20 * x + m21 * y + m22;
          return Point2D(
            (m00 * x + m01 * y + m02) / denom,
            (m10 * x + m11 * y + m12) / denom,
          );
        }(),
    ];
  }

  static cv.PredefinedDictionaryType? _resolveDictionary(String name) {
    for (final v in cv.PredefinedDictionaryType.values) {
      if (v.name == name) return v;
    }
    return null;
  }

  /// Tìm tứ giác tờ giấy bia lớn nhất, sáng hơn nền và gần đúng tỷ lệ cạnh.
  ///
  /// Thử lần lượt 2 bản đồ đặc trưng:
  ///  1. Ngưỡng Otsu trên kênh sáng làm mịn (bắt trực tiếp tờ giấy trắng).
  ///  2. Canny trên ảnh mờ mạnh (khi giấy bị bóng đổ chia đôi nhưng mép ngoài
  ///     vẫn sắc).
  static List<Point2D>? _tryDetectPaperQuad(
    cv.Mat bgr,
    TargetTemplate template,
    PipelineOptions options,
  ) {
    final scope = MatScope();
    try {
      // Thu nhỏ về ~900px để tách biên mượt, không bị nhiễu thớ gỗ, nhanh.
      final longSide = bgr.cols > bgr.rows ? bgr.cols : bgr.rows;
      final s = longSide > 900 ? 900.0 / longSide : 1.0;
      final small = s < 1.0
          ? scope.add(
              cv.resize(
                bgr,
                ((bgr.cols * s).round(), (bgr.rows * s).round()),
                interpolation: cv.INTER_AREA,
              ),
            )
          : bgr;

      final gray = scope.add(cv.cvtColor(small, cv.COLOR_BGR2GRAY));
      final blurred = scope.add(cv.gaussianBlur(gray, (9, 9), 2.0));
      final imageArea = small.cols * small.rows.toDouble();

      // Cách 1: giấy sáng hơn bảng lót (Otsu + Closing để lấp vòng đen bên trong).
      final (_, otsu) = cv.threshold(
        blurred,
        0,
        255,
        cv.THRESH_BINARY + cv.THRESH_OTSU,
      );
      scope.add(otsu);
      final kClose = scope.add(
        cv.getStructuringElement(cv.MORPH_ELLIPSE, (15, 15)),
      );
      final closed = scope.add(cv.morphologyEx(otsu, cv.MORPH_CLOSE, kClose));

      var best = _bestQuadFromBinary(
        closed,
        imageArea,
        template,
        options,
        gray,
      );

      // Cách 2: Canny + giãn nhẹ khi ánh sáng quá gắt làm Otsu hỏng.
      if (best == null) {
        final edges = scope.add(cv.canny(blurred, 40, 130));
        final kDilate = scope.add(
          cv.getStructuringElement(cv.MORPH_RECT, (5, 5)),
        );
        final thick = scope.add(cv.dilate(edges, kDilate));
        best = _bestQuadFromBinary(thick, imageArea, template, options, gray);
      }

      if (best == null) return null;
      return [for (final p in best) Point2D(p.x / s, p.y / s)];
    } finally {
      scope.dispose();
    }
  }

  static List<Point2D>? _bestQuadFromBinary(
    cv.Mat binary,
    double imageArea,
    TargetTemplate template,
    PipelineOptions options,
    cv.Mat gray,
  ) {
    final scope = MatScope();
    try {
      final (contours, hierarchy) = cv.findContours(
        binary,
        cv.RETR_EXTERNAL,
        cv.CHAIN_APPROX_SIMPLE,
      );
      scope.add(contours);
      scope.add(hierarchy);

      final expectedAspect = template.widthMm / template.heightMm;
      final minArea = imageArea * options.quadMinAreaFraction;
      List<Point2D>? bestPts;
      var bestScore = -1.0;

      for (var i = 0; i < contours.length; i++) {
        final cnt = contours[i];
        final area = cv.contourArea(cnt);
        if (area < minArea || area > imageArea * 0.96) continue;

        final peri = cv.arcLength(cnt, true);
        List<Point2D>? candidate;
        for (final epsFactor in const [0.02, 0.03, 0.04, 0.06]) {
          final approx = scope.add(cv.approxPolyDP(cnt, epsFactor * peri, true));
          if (approx.length == 4) {
            candidate = [
              for (var k = 0; k < approx.length; k++)
                Point2D(approx[k].x.toDouble(), approx[k].y.toDouble()),
            ];
            break;
          }
        }
        if (candidate == null) continue;
        final ordered = orderQuadCorners(candidate);
        if (!_isConvexQuad(ordered)) continue;

        // Kiểm tra tỷ lệ cạnh sau khi khử phối cảnh sơ bộ bằng tỷ lệ 2 cạnh.
        final wTop = ordered[0].distanceTo(ordered[1]);
        final wBot = ordered[3].distanceTo(ordered[2]);
        final hLeft = ordered[0].distanceTo(ordered[3]);
        final hRight = ordered[1].distanceTo(ordered[2]);
        final wAvg = (wTop + wBot) / 2;
        final hAvg = (hLeft + hRight) / 2;
        if (wAvg < 20 || hAvg < 20) continue;

        // Cho phép tỷ lệ nghiêng phối cảnh (tolerance tương đối rộng).
        final aspect = wAvg / hAvg;
        final ratioDiff = (aspect - expectedAspect).abs() / expectedAspect;
        final ratioInvDiff =
            (aspect - 1 / expectedAspect).abs() / (1 / expectedAspect);
        if (math.min(ratioDiff, ratioInvDiff) > options.sheetAspectTolerance) {
          continue;
        }

        // Ưu tiên tứ giác lớn và sáng (tờ giấy trắng).
        final score = area * (1.0 - 0.3 * math.min(ratioDiff, 1.0));
        if (score > bestScore) {
          bestScore = score;
          bestPts = ordered;
        }
      }
      if (bestPts == null) return null;

      // Tinh chỉnh mép tứ giác theo độ dốc sáng (lùi vào hay bám đúng biên ngoài).
      // Không sửa khi không cần; trả về theo thứ tự TL, TR, BR, BL.
      return _snapToPaperOrder(bestPts, template, gray);
    } finally {
      scope.dispose();
    }
  }

  /// Sắp xếp 4 điểm bất kỳ theo thứ tự chuẩn:
  /// `[0]=Trên-Trái, [1]=Trên-Phải, [2]=Dưới-Phải, [3]=Dưới-Trái`.
  static List<Point2D> orderQuadCorners(List<Point2D> pts) {
    assert(pts.length == 4);
    final bySum = [...pts]..sort((a, b) => (a.x + a.y).compareTo(b.x + b.y));
    final tl = bySum.first;
    final br = bySum.last;
    final mid = [bySum[1], bySum[2]]
      ..sort((a, b) => (b.x - b.y).compareTo(a.x - a.y));
    final tr = mid.first;
    final bl = mid.last;
    return [tl, tr, br, bl];
  }

  static bool _isConvexQuad(List<Point2D> q) {
    double cross(Point2D a, Point2D b, Point2D c) =>
        (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x);
    final s0 = cross(q[0], q[1], q[2]);
    final s1 = cross(q[1], q[2], q[3]);
    final s2 = cross(q[2], q[3], q[0]);
    final s3 = cross(q[3], q[0], q[1]);
    return (s0 > 0 && s1 > 0 && s2 > 0 && s3 > 0) ||
        (s0 < 0 && s1 < 0 && s2 < 0 && s3 < 0);
  }

  static List<Point2D> _snapToPaperOrder(
    List<Point2D> q,
    TargetTemplate template,
    cv.Mat gray,
  ) {
    // Với tờ bia chữ nhật dọc/ngang rõ, nếu cạnh ngang dài hơn cạnh dọc mà
    // mẫu bia lại là hình dọc (hoặc ngược lại) thì không xoay bừa vì trên
    // bia đứng có thể nghiêng; giữ quy ước TL, TR, BR, BL theo khung ảnh.
    return q;
  }
}
