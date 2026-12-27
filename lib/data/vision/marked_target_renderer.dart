import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../core/geometry/point2d.dart';
import '../../domain/entities/enums.dart';
import '../../domain/entities/score_zone.dart';
import '../../domain/entities/target_template.dart';
import '../../domain/scoring/round_analyzer.dart';
import '../../domain/scoring/scored_shot.dart';
import 'mat_scope.dart';
import 'perspective_rectifier.dart';
import 'vision_image_io.dart';

/// Vẽ vòng bao lỗ đạn, mã số `#1, #2...`, điểm, dấu thập đỏ **MPI** và vòng
/// độ chụm **Extreme Spread** lên ảnh bia đã nắn phẳng để lưu lịch sử & xuất PDF.
class MarkedTargetRenderer {
  const MarkedTargetRenderer._();

  /// Render ảnh đánh dấu trong Isolate nền; đảm bảo giải phóng mọi Mat native.
  static Future<Uint8List> renderInIsolate({
    required Uint8List rectifiedJpeg,
    required TargetTemplate template,
    required RoundAnalysis analysis,
    int jpegQuality = 88,
  }) {
    return Isolate.run(
      () => renderSync(
        rectifiedJpeg: rectifiedJpeg,
        template: template,
        analysis: analysis,
        jpegQuality: jpegQuality,
      ),
    );
  }

  static Uint8List renderSync({
    required Uint8List rectifiedJpeg,
    required TargetTemplate template,
    required RoundAnalysis analysis,
    int jpegQuality = 88,
  }) {
    final scope = MatScope();
    try {
      final img = scope.add(cv.imdecode(rectifiedJpeg, cv.IMREAD_COLOR));
      if (img.isEmpty) return rectifiedJpeg;

      final pxPerMm = img.cols / template.widthMm;
      final mapper = TargetCoordinateMapper(
        template: template,
        widthPx: img.cols,
        heightPx: img.rows,
        pxPerMm: pxPerMm,
      );

      final scaleFactor = (math.max(img.cols, img.rows) / 1200.0).clamp(0.7, 2.0);
      final lineThin = math.max(1, (1.5 * scaleFactor).round());
      final lineMed = math.max(2, (2.5 * scaleFactor).round());
      final fontScale = 0.62 * scaleFactor;

      // 1. Vẽ nhẹ tâm ngắm (0, 0) & các vùng đa giác (nếu bia đa giác).
      final originPx = mapper.targetMmToPixel(Point2D.origin);
      final ox = originPx.x.round();
      final oy = originPx.y.round();
      final cross = (12 * scaleFactor).round();
      final cyan = cv.Scalar(220, 220, 0); // BGR
      cv.line(img, cv.Point(ox - cross, oy), cv.Point(ox + cross, oy), cyan,
          thickness: lineThin);
      cv.line(img, cv.Point(ox, oy - cross), cv.Point(ox, oy + cross), cyan,
          thickness: lineThin);

      if (template is PolygonTemplate) {
        for (final zone in template.zones.cast<PolygonZone>()) {
          final pts = [
            for (final v in zone.vertices)
              () {
                final p = mapper.targetMmToPixel(v);
                return cv.Point(p.x.round(), p.y.round());
              }(),
          ];
          final vecs = scope.add(cv.VecVecPoint.fromList([pts]));
          cv.polylines(img, vecs, true, cyan, thickness: lineThin);
        }
      }

      // 2. Vòng tròn độ chụm Extreme Spread (nếu >= 2 viên).
      final group = analysis.group;
      if (group != null && group.spreadPair != null && analysis.shots.length >= 2) {
        final (i, j) = group.spreadPair!;
        final a = analysis.shots[i].hole.center;
        final b = analysis.shots[j].hole.center;
        final mid = Point2D((a.x + b.x) / 2, (a.y + b.y) / 2);
        final midPx = mapper.targetMmToPixel(mid);
        final radPx = (group.extremeSpreadMm / 2.0 * pxPerMm).round();
        if (radPx > 2) {
          cv.circle(
            img,
            cv.Point(midPx.x.round(), midPx.y.round()),
            radPx,
            cv.Scalar(255, 180, 90), // xanh lơ nhạt
            thickness: lineThin,
          );
        }
      }

      // 3. Vẽ từng lỗ đạn theo màu trạng thái.
      final holeRadiusPx = math.max(
        (8 * scaleFactor).round(),
        (analysis.caliberMm / 2.0 * pxPerMm).round(),
      );

      for (final shot in analysis.shots) {
        final p = mapper.targetMmToPixel(shot.hole.center);
        final cx = p.x.round();
        final cy = p.y.round();
        final color = _colorForShot(shot);

        cv.circle(img, cv.Point(cx, cy), holeRadiusPx, color, thickness: lineMed);
        cv.circle(img, cv.Point(cx, cy), math.max(2, lineMed), color,
            thickness: -1);

        final tag = '#${shot.number}(${shot.isInnerTen ? '${shot.score}X' : '${shot.score}'})';
        final tx = (cx + holeRadiusPx + 4).clamp(4, img.cols - 120);
        final ty = (cy - holeRadiusPx - 4).clamp(24, img.rows - 8);
        // Viền đen chữ màu để đọc rõ trên cả nền trắng lẫn vòng đen.
        cv.putText(
          img,
          tag,
          cv.Point(tx, ty),
          cv.FONT_HERSHEY_SIMPLEX,
          fontScale,
          cv.Scalar(0, 0, 0),
          thickness: lineMed + 2,
        );
        cv.putText(
          img,
          tag,
          cv.Point(tx, ty),
          cv.FONT_HERSHEY_SIMPLEX,
          fontScale,
          color,
          thickness: lineMed,
        );
      }

      // 4. Dấu thập đỏ cho MPI (điểm chạm trung bình).
      if (group != null) {
        final mp = mapper.targetMmToPixel(group.mpi);
        final mx = mp.x.round();
        final my = mp.y.round();
        final arm = (18 * scaleFactor).round();
        final red = cv.Scalar(30, 30, 245); // BGR đỏ nổi bật
        cv.line(img, cv.Point(mx - arm, my), cv.Point(mx + arm, my), red,
            thickness: lineMed + 1);
        cv.line(img, cv.Point(mx, my - arm), cv.Point(mx, my + arm), red,
            thickness: lineMed + 1);
        cv.circle(img, cv.Point(mx, my), (6 * scaleFactor).round(), red,
            thickness: lineThin);
        cv.putText(
          img,
          'MPI',
          cv.Point((mx + arm + 4).clamp(4, img.cols - 60),
              (my + 6).clamp(24, img.rows - 8)),
          cv.FONT_HERSHEY_SIMPLEX,
          fontScale,
          red,
          thickness: lineMed,
        );
      }

      return VisionImageIo.encodeJpeg(img, jpegQuality);
    } finally {
      scope.dispose();
    }
  }

  /// Quy ước màu BGR (OpenCV) khớp giao diện kiểm duyệt:
  ///  * Xanh dương: chấm / chỉnh thủ công
  ///  * Vàng: nghi vấn chồng lỗ hoặc độ tin cậy thấp (< 0.7)
  ///  * Cam: đạn liếm vạch / sát biên
  ///  * Xanh lá: tin cậy cao
  static cv.Scalar _colorForShot(ScoredShot shot) {
    if (shot.hole.source == HoleSource.manual) {
      return cv.Scalar(245, 150, 30); // Xanh dương
    }
    if (shot.hole.isSuspectedOverlap || shot.hole.confidence < 0.7) {
      return cv.Scalar(0, 220, 255); // Vàng
    }
    if (shot.isLineBreaker || shot.isNearBoundary) {
      return cv.Scalar(0, 145, 255); // Cam
    }
    return cv.Scalar(60, 220, 60); // Xanh lá
  }
}
