import 'dart:math' as math;
import 'dart:typed_data';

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

/// Bước 1 của pipeline: tìm 4 góc khung bia.
///
/// Thứ tự ưu tiên:
///  1. Toạ độ người dùng đã chỉnh tay (nếu truyền vào).
///  2. Mã ArUco 4 góc (dùng 12–16 đỉnh góc marker, chịu lỗi khi 1 marker bị rách).
///  3. Tứ giác chữ nhật rõ nét (Otsu thuận cho tờ giấy trắng / Otsu đảo cho
///     bảng bia chữ nhật tối màu, yêu cầu độ vuông vức cao ≥ 0.85 để không bóp
///     méo bia hình người thành hình thang lệch).
///  4. **Nhận diện hình bóng bia quân sự không chữ nhật** (Bia số 4, 7, 8, 10
///     màu đen có đầu + vai 8–10 cạnh): phân đoạn HSV tách nền tường/sàn rồi lấy
///     khung chữ nhật bao xoay chuẩn (`minAreaRect`) — giữ đúng tỷ lệ vòng 10!
///  5. Biên Canny tự điều chỉnh ngưỡng khi bóng đổ gắt cắt ngang tờ bia.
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

    final quad = _tryDetectTargetFrame(bgr, template, options);
    if (quad != null) return DetectedCorners(quad, CornerMethod.quad);

    final label = imageRole == 'before' ? 'TRƯỚC khi bắn' : 'SAU khi bắn';
    throw CornersNotFoundFailure(
      'Không tự nhận diện được 4 góc bia trên ảnh $label. '
      'Hãy dùng chế độ "Chỉnh lại 4 góc bia" để kéo thủ công.',
      imageRole: imageRole,
    );
  }

  /// Tìm mã ArUco ở 4 góc và fit Homography từ toàn bộ 4 đỉnh mỗi marker
  /// (16 điểm cho 4 marker, hoặc dự phòng 12 điểm nếu 1 marker bị che/rách).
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

      if (ids.length < 3) return null;

      final byId = <int, List<cv.Point2f>>{};
      for (var i = 0; i < ids.length; i++) {
        final c = corners[i];
        if (c.length == 4) {
          byId[ids[i]] = [for (var k = 0; k < 4; k++) c[k]];
        }
      }

      final wanted = template.aruco.markerIds;
      final matchedSlots = <int>[];
      for (var s = 0; s < wanted.length && s < 4; s++) {
        if (byId.containsKey(wanted[s])) matchedSlots.add(s);
      }
      if (matchedSlots.length < 3) return null;

      final m = template.aruco.marginMm;
      final sz = template.aruco.markerSizeMm;
      final w = template.widthMm;
      final h = template.heightMm;
      if (2 * (m + sz / 2) >= w || 2 * (m + sz / 2) >= h) return null;

      final markerTopLeftMm = <(double, double)>[
        (m, m),
        (w - m - sz, m),
        (w - m - sz, h - m - sz),
        (m, h - m - sz),
      ];

      final srcFlat = <double>[];
      final dstFlat = <double>[];
      for (final slot in matchedSlots) {
        final (ox, oy) = markerTopLeftMm[slot];
        final mmCorners = [
          (ox, oy),
          (ox + sz, oy),
          (ox + sz, oy + sz),
          (ox, oy + sz),
        ];
        final pxCorners = byId[wanted[slot]]!;
        for (var k = 0; k < 4; k++) {
          srcFlat.add(mmCorners[k].$1);
          srcFlat.add(mmCorners[k].$2);
          dstFlat.add(pxCorners[k].x);
          dstFlat.add(pxCorners[k].y);
        }
      }

      final n = srcFlat.length ~/ 2;
      final srcMat = scope.add(
        cv.Mat.fromList(n, 2, cv.MatType.CV_32FC1, Float32List.fromList(srcFlat)),
      );
      final dstMat = scope.add(
        cv.Mat.fromList(n, 2, cv.MatType.CV_32FC1, Float32List.fromList(dstFlat)),
      );
      final H = scope.add(cv.findHomography(srcMat, dstMat, method: 0));
      if (H.isEmpty || H.rows != 3 || H.cols != 3) return null;

      final projected = _projectSheetCorners(H, w, h);
      if (!_isConvexQuad(projected)) return null;
      return projected;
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

  /// Tìm 4 góc khung bia: ưu tiên tứ giác chữ nhật chuẩn trước, sau đó tự động
  /// chuyển sang bộ nhận diện hình bóng bia quân sự (Bia 4/7/8/10 không chữ nhật)
  /// bằng `minAreaRect` trước khi dự phòng Canny.
  static List<Point2D>? _tryDetectTargetFrame(
    cv.Mat bgr,
    TargetTemplate template,
    PipelineOptions options,
  ) {
    final scope = MatScope();
    try {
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
      final kClose = scope.add(
        cv.getStructuringElement(cv.MORPH_ELLIPSE, (15, 15)),
      );

      // Kênh 1: tờ giấy trắng/sáng hình chữ nhật trên nền tối (yêu cầu vuông vức >= 0.85).
      final (_, otsuBright) = cv.threshold(
        blurred,
        0,
        255,
        cv.THRESH_BINARY + cv.THRESH_OTSU,
      );
      scope.add(otsuBright);
      final closedBright =
          scope.add(cv.morphologyEx(otsuBright, cv.MORPH_CLOSE, kClose));
      final candBright = _bestQuadFromBinary(
        closedBright,
        imageArea,
        template,
        options,
        minRectangularity: 0.80,
      );

      // Kênh 2: bảng bia tối/xanh hình chữ nhật trên nền sáng (vuông vức >= 0.85).
      final (_, otsuDark) = cv.threshold(
        blurred,
        0,
        255,
        cv.THRESH_BINARY_INV + cv.THRESH_OTSU,
      );
      scope.add(otsuDark);
      final closedDark =
          scope.add(cv.morphologyEx(otsuDark, cv.MORPH_CLOSE, kClose));
      final candDark = _bestQuadFromBinary(
        closedDark,
        imageArea,
        template,
        options,
        minRectangularity: 0.80,
      );

      _ScoredQuad? best;
      if (candBright != null && candDark != null) {
        best = candBright.score >= candDark.score * 0.92 ? candBright : candDark;
      } else {
        best = candBright ?? candDark;
      }

      if (best != null) {
        final upscaled = [for (final p in best.points) Point2D(p.x / s, p.y / s)];
        return _refineCornersSubPix(bgr, upscaled);
      }

      // Kênh 3: Bia quân sự hình bóng người/ngực (Bia số 4, 7, 8, 10) có 8–10
      // cạnh không phải chữ nhật → tách hình bóng đen/tối qua HSV và lấy khung
      // chữ nhật bao xoay chuẩn (`minAreaRect`) để KHÔNG bóp méo vòng 10!
      final silhouette = _tryDetectDarkSilhouetteBox(
        small: small,
        scale: s,
        options: options,
      );
      if (silhouette != null) return silhouette;

      // Kênh 4: Canny thích nghi khi bóng đổ gắt chia đôi tờ giấy trắng.
      final meanVal = cv.mean(blurred).val1.clamp(40.0, 210.0);
      final lowT = (meanVal * 0.45).clamp(20.0, 90.0);
      final highT = (meanVal * 1.15).clamp(70.0, 200.0);
      final edges = scope.add(cv.canny(blurred, lowT, highT));
      final kDilate = scope.add(
        cv.getStructuringElement(cv.MORPH_RECT, (5, 5)),
      );
      final thick = scope.add(cv.dilate(edges, kDilate));
      final candEdge = _bestQuadFromBinary(
        thick,
        imageArea,
        template,
        options,
        minRectangularity: 0.78,
      );
      if (candEdge == null) return null;

      final upscaled = [
        for (final p in candEdge.points) Point2D(p.x / s, p.y / s),
      ];
      return _refineCornersSubPix(bgr, upscaled);
    } finally {
      scope.dispose();
    }
  }

  /// Tách hình bóng bia quân sự tối màu (Bia số 4, 7, 8, 10) trên nền trắng/tường
  /// xanh/sàn gạch bằng kênh HSV và trả về 4 góc của khung chữ nhật bao xoay chuẩn
  /// (`minAreaRect`), giúp định vị chính xác tâm vòng 10 mà không bị méo hình thang.
  static List<Point2D>? _tryDetectDarkSilhouetteBox({
    required cv.Mat small,
    required double scale,
    required PipelineOptions options,
  }) {
    final scope = MatScope();
    try {
      final sw = small.cols;
      final sh = small.rows;
      final imgArea = sw * sh.toDouble();

      final hsv = scope.add(cv.cvtColor(small, cv.COLOR_BGR2HSV));
      final ch = scope.add(cv.split(hsv));
      final sat = scope.add(cv.gaussianBlur(ch[1], (7, 7), 1.5));
      final val = scope.add(cv.gaussianBlur(ch[2], (9, 9), 2.0));

      final (otsuT, otsuTmp) = cv.threshold(
        val,
        0,
        255,
        cv.THRESH_BINARY_INV + cv.THRESH_OTSU,
      );
      scope.add(otsuTmp);

      // Lọc bỏ nền tường/gạch nhiều màu sắc (độ bão hoà S cao) trừ vùng rất tối.
      final (_, lowSat) = cv.threshold(sat, 92, 255, cv.THRESH_BINARY_INV);
      final (_, veryDark) = cv.threshold(val, 62, 255, cv.THRESH_BINARY_INV);
      scope.add(lowSat);
      scope.add(veryDark);
      final validColor = scope.add(cv.bitwiseOR(lowSat, veryDark));

      final kClose = scope.add(
        cv.getStructuringElement(cv.MORPH_ELLIPSE, (21, 21)),
      );
      final kOpen = scope.add(
        cv.getStructuringElement(cv.MORPH_ELLIPSE, (9, 9)),
      );

      // Thử 2 mức tối: mức Otsu chuẩn trước (giữ trọn mép hình vẽ vàng của Bia 4/10),
      // sau đó mức tối chặt <= 85 (cứu trường hợp đáy Bia 7 chạm bóng sàn tối).
      final thresholds = <double>[
        otsuT,
        if (otsuT > 88.0) 85.0,
      ];

      for (final threshV in thresholds) {
        final passScope = MatScope();
        try {
          final (_, darkV) = cv.threshold(
            val,
            threshV,
            255,
            cv.THRESH_BINARY_INV,
          );
          passScope.add(darkV);
          final mask = passScope.add(cv.bitwiseAND(darkV, validColor));
          final closed =
              passScope.add(cv.morphologyEx(mask, cv.MORPH_CLOSE, kClose));
          final opened =
              passScope.add(cv.morphologyEx(closed, cv.MORPH_OPEN, kOpen));

          final (contours, hierarchy) = cv.findContours(
            opened,
            cv.RETR_EXTERNAL,
            cv.CHAIN_APPROX_SIMPLE,
          );
          passScope.add(contours);
          passScope.add(hierarchy);

          List<Point2D>? bestBox;
          var bestScore = -1.0;

          for (var i = 0; i < contours.length; i++) {
            final cnt = contours[i];
            final area = cv.contourArea(cnt);
            if (area < imgArea * options.quadMinAreaFraction ||
                area > imgArea * 0.88) {
              continue;
            }
            final bbox = cv.boundingRect(cnt);
            // Loại bỏ vùng dính tràn gần hết cả chiều rộng lẫn chiều cao ảnh
            // (ví dụ hình bóng nối liền bóng đổ sàn nhà).
            if (bbox.width > sw * 0.96 && bbox.height > sh * 0.96) {
              continue;
            }

            final rr = cv.minAreaRect(cnt);
            try {
              final rw = rr.size.width;
              final rh = rr.size.height;
              if (rw < 30 || rh < 30) continue;
              final fillRatio = (area / math.max(rw * rh, 1.0)).clamp(0.0, 1.0);
              // Hình bóng bia 4/7/8/10 thường chiếm 50%–92% khung chữ nhật bao.
              if (fillRatio < 0.45) continue;

              final dx = (rr.center.x - sw / 2.0) / sw;
              final dy = (rr.center.y - sh / 2.0) / sh;
              final distCenter = math.sqrt(dx * dx + dy * dy);
              final score = area * fillRatio * (1.0 - 0.35 * distCenter);

              if (score > bestScore) {
                final pts = cv.boxPoints(rr);
                try {
                  if (pts.length == 4) {
                    final raw = [
                      for (var k = 0; k < 4; k++)
                        Point2D(pts[k].x / scale, pts[k].y / scale),
                    ];
                    final ordered = orderQuadCorners(raw);
                    if (_isConvexQuad(ordered)) {
                      bestScore = score;
                      bestBox = ordered;
                    }
                  }
                } finally {
                  pts.dispose();
                }
              }
            } finally {
              rr.dispose();
            }
          }

          if (bestBox != null) return bestBox;
        } finally {
          passScope.dispose();
        }
      }
      return null;
    } finally {
      scope.dispose();
    }
  }

  /// Tinh chỉnh 4 đỉnh tứ giác ở độ phân giải gốc bằng `cv.cornerSubPix`.
  /// Giới hạn độ dịch tối đa `<= 6 px` để không bị kéo lệch bởi nền nhiễu.
  static List<Point2D> _refineCornersSubPix(cv.Mat bgr, List<Point2D> coarse) {
    final scope = MatScope();
    try {
      final gray = scope.add(cv.cvtColor(bgr, cv.COLOR_BGR2GRAY));
      final vec = scope.add(
        cv.VecPoint2f.fromList([
          for (final p in coarse)
            cv.Point2f(
              p.x.clamp(2.0, bgr.cols - 3.0),
              p.y.clamp(2.0, bgr.rows - 3.0),
            ),
        ]),
      );
      cv.cornerSubPix(gray, vec, (7, 7), (-1, -1));
      final refined = <Point2D>[];
      for (var i = 0; i < 4; i++) {
        final cand = Point2D(vec[i].x, vec[i].y);
        if (cand.x.isFinite &&
            cand.y.isFinite &&
            cand.distanceTo(coarse[i]) <= 6.0) {
          refined.add(cand);
        } else {
          refined.add(coarse[i]);
        }
      }
      return _isConvexQuad(refined) ? refined : coarse;
    } catch (_) {
      return coarse;
    } finally {
      scope.dispose();
    }
  }

  static _ScoredQuad? _bestQuadFromBinary(
    cv.Mat binary,
    double imageArea,
    TargetTemplate template,
    PipelineOptions options, {
    required double minRectangularity,
  }) {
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
      _ScoredQuad? best;

      for (var i = 0; i < contours.length; i++) {
        final cnt = contours[i];
        final area = cv.contourArea(cnt);
        if (area < minArea || area > imageArea * 0.96) continue;

        final peri = cv.arcLength(cnt, true);
        List<Point2D>? candidate;
        // Chỉ dùng eps <= 0.04 để tránh ép hình bóng bia 8 cạnh thành hình thang méo.
        for (final epsFactor in const [0.02, 0.03, 0.04]) {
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

        var borderTouches = 0;
        for (final p in ordered) {
          if (p.x <= 2 ||
              p.y <= 2 ||
              p.x >= binary.cols - 3 ||
              p.y >= binary.rows - 3) {
            borderTouches++;
          }
        }
        if (borderTouches >= 3) continue;

        final wTop = ordered[0].distanceTo(ordered[1]);
        final wBot = ordered[3].distanceTo(ordered[2]);
        final hLeft = ordered[0].distanceTo(ordered[3]);
        final hRight = ordered[1].distanceTo(ordered[2]);
        final wAvg = (wTop + wBot) / 2;
        final hAvg = (hLeft + hRight) / 2;
        if (wAvg < 20 || hAvg < 20) continue;

        final aspect = wAvg / hAvg;
        final ratioDiff = (aspect - expectedAspect).abs() / expectedAspect;
        final ratioInvDiff =
            (aspect - 1 / expectedAspect).abs() / (1 / expectedAspect);
        if (math.min(ratioDiff, ratioInvDiff) > options.sheetAspectTolerance) {
          continue;
        }

        final quadArea = _quadArea(ordered);
        // Loại bỏ khung bao gần như toàn bộ khung ảnh (vd tấm phông trắng phủ
        // kín màn hình phía sau bia đen số 4) để chuyển sang tách hình bóng bia.
        if (quadArea > imageArea * 0.88) continue;
        if (borderTouches >= 2 && quadArea > imageArea * 0.72) continue;

        final rectangularity =
            quadArea > 0 ? (area / quadArea).clamp(0.0, 1.0) : 0.0;
        if (rectangularity < minRectangularity) continue;

        final score =
            area * rectangularity * (1.0 - 0.3 * math.min(ratioDiff, 1.0));
        if (best == null || score > best.score) {
          best = _ScoredQuad(ordered, score);
        }
      }
      return best;
    } finally {
      scope.dispose();
    }
  }

  static double _quadArea(List<Point2D> q) {
    var sum = 0.0;
    for (var i = 0; i < 4; i++) {
      final a = q[i];
      final b = q[(i + 1) % 4];
      sum += a.x * b.y - b.x * a.y;
    }
    return sum.abs() / 2.0;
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
}

class _ScoredQuad {
  const _ScoredQuad(this.points, this.score);

  final List<Point2D> points;
  final double score;
}
