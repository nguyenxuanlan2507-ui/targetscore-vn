import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../core/geometry/point2d.dart';
import '../../domain/entities/military_catalog.dart';
import '../../domain/entities/score_zone.dart';
import '../../domain/entities/target_template.dart';
import '../../domain/scoring/round_analyzer.dart';
import 'mat_scope.dart';
import 'perspective_rectifier.dart';
import 'vision_image_io.dart';

/// Vẽ vòng bao lỗ đạn lên ảnh bia đã nắn phẳng để lưu lịch sử & xuất PDF:
///  * **Màu ĐỎ**: Lỗ đạn MỚI (loạt bắn hiện tại) + mã `#1, #2...` & điểm / Trúng.
///  * **Màu VÀNG**: Lỗ đạn CŨ (từ các loạt bắn trước trên cùng tấm bia) + nhãn `L1`, `L2`...
///  * **Chú thích (Legend)** in rõ ở góc trên ảnh.
class MarkedTargetRenderer {
  const MarkedTargetRenderer._();

  /// Render ảnh đánh dấu trong Isolate nền; đảm bảo giải phóng mọi Mat native.
  static Future<Uint8List> renderInIsolate({
    required Uint8List rectifiedJpeg,
    required TargetTemplate template,
    required RoundAnalysis analysis,
    List<PreviousHole> previousHoles = const [],
    TargetScoringMode scoringMode = TargetScoringMode.ring5To10,
    int? seriesNumber,
    int jpegQuality = 88,
  }) {
    return Isolate.run(
      () => renderSync(
        rectifiedJpeg: rectifiedJpeg,
        template: template,
        analysis: analysis,
        previousHoles: previousHoles,
        scoringMode: scoringMode,
        seriesNumber: seriesNumber,
        jpegQuality: jpegQuality,
      ),
    );
  }

  static Uint8List renderSync({
    required Uint8List rectifiedJpeg,
    required TargetTemplate template,
    required RoundAnalysis analysis,
    List<PreviousHole> previousHoles = const [],
    TargetScoringMode scoringMode = TargetScoringMode.ring5To10,
    int? seriesNumber,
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

      final scaleFactor =
          (math.max(img.cols, img.rows) / 1200.0).clamp(0.7, 2.0);
      final lineThin = math.max(1, (1.5 * scaleFactor).round());
      final lineMed = math.max(2, (2.5 * scaleFactor).round());
      final fontScale = 0.58 * scaleFactor;

      // Màu chuẩn BGR (OpenCV):
      final colorNewRed = cv.Scalar(35, 35, 250); // ĐỎ: Lỗ mới
      final colorOldYellow = cv.Scalar(0, 220, 255); // VÀNG: Lỗ cũ
      final colorCyan = cv.Scalar(235, 220, 30); // Xanh lơ: tâm / MPI / đa giác

      // 1. Vẽ nhẹ tâm ngắm (0, 0) & khung đa giác nếu là bia đa giác.
      final originPx = mapper.targetMmToPixel(Point2D.origin);
      final ox = originPx.x.round();
      final oy = originPx.y.round();
      final cross = (10 * scaleFactor).round();
      cv.line(img, cv.Point(ox - cross, oy), cv.Point(ox + cross, oy), colorCyan,
          thickness: lineThin);
      cv.line(img, cv.Point(ox, oy - cross), cv.Point(ox, oy + cross), colorCyan,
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
          cv.polylines(img, vecs, true, colorCyan, thickness: lineThin);
        }
      }

      final holeRadiusPx = math.max(
        (8 * scaleFactor).round(),
        (analysis.caliberMm / 2.0 * pxPerMm).round(),
      );

      // 2. Vẽ LỖ ĐẠN CŨ (loạt trước) bằng màu VÀNG.
      for (final prev in previousHoles) {
        final p = mapper.targetMmToPixel(Point2D(prev.xMm, prev.yMm));
        final cx = p.x.round();
        final cy = p.y.round();
        cv.circle(
          img,
          cv.Point(cx, cy),
          holeRadiusPx,
          colorOldYellow,
          thickness: lineMed,
        );
        cv.circle(
          img,
          cv.Point(cx, cy),
          math.max(2, lineThin),
          colorOldYellow,
          thickness: -1,
        );
        final tag = 'L${prev.seriesNumber}';
        final tx = (cx + holeRadiusPx + 3).clamp(4, img.cols - 80);
        final ty = (cy + holeRadiusPx + 4).clamp(24, img.rows - 8);
        cv.putText(img, tag, cv.Point(tx, ty), cv.FONT_HERSHEY_SIMPLEX,
            fontScale * 0.85, cv.Scalar(0, 0, 0),
            thickness: lineMed + 1);
        cv.putText(img, tag, cv.Point(tx, ty), cv.FONT_HERSHEY_SIMPLEX,
            fontScale * 0.85, colorOldYellow,
            thickness: lineThin);
      }

      // 3. Vòng tròn độ chụm Extreme Spread cho loạt hiện tại (nếu >= 2 viên).
      final group = analysis.group;
      if (group != null &&
          group.spreadPair != null &&
          analysis.shots.length >= 2) {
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
            colorCyan,
            thickness: lineThin,
          );
        }
      }

      // 4. Vẽ LỖ ĐẠN MỚI (loạt hiện tại) bằng màu ĐỎ.
      for (final shot in analysis.shots) {
        final p = mapper.targetMmToPixel(shot.hole.center);
        final cx = p.x.round();
        final cy = p.y.round();

        // Đĩa đỏ mờ nổi bật + viền đỏ đậm.
        cv.circle(
          img,
          cv.Point(cx, cy),
          holeRadiusPx,
          colorNewRed,
          thickness: lineMed + 1,
        );
        cv.circle(
          img,
          cv.Point(cx, cy),
          math.max(3, lineMed),
          colorNewRed,
          thickness: -1,
        );

        final scoreLabel = scoringMode == TargetScoringMode.hitMiss
            ? (shot.isMiss ? 'Truot' : 'Trung')
            : (shot.isInnerTen ? '${shot.score}X' : '${shot.score}');
        final tag = '#${shot.number}($scoreLabel)';
        final tx = (cx + holeRadiusPx + 4).clamp(4, img.cols - 150);
        final ty = (cy - holeRadiusPx - 4).clamp(26, img.rows - 8);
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
          colorNewRed,
          thickness: lineMed,
        );
      }

      // 5. Dấu thập xanh lơ cho MPI (điểm chạm trung bình loạt hiện tại).
      if (group != null) {
        final mp = mapper.targetMmToPixel(group.mpi);
        final mx = mp.x.round();
        final my = mp.y.round();
        final arm = (16 * scaleFactor).round();
        cv.line(img, cv.Point(mx - arm, my), cv.Point(mx + arm, my), colorCyan,
            thickness: lineMed);
        cv.line(img, cv.Point(mx, my - arm), cv.Point(mx, my + arm), colorCyan,
            thickness: lineMed);
        cv.putText(
          img,
          'MPI',
          cv.Point((mx + arm + 4).clamp(4, img.cols - 60),
              (my + 6).clamp(24, img.rows - 8)),
          cv.FONT_HERSHEY_SIMPLEX,
          fontScale * 0.85,
          colorCyan,
          thickness: lineMed,
        );
      }

      // 6. Hộp chú thích màu (Legend) ngay góc trên bên trái ảnh.
      final boxW = (340 * scaleFactor).round().clamp(180, img.cols - 16);
      final boxH = (76 * scaleFactor).round().clamp(48, img.rows - 16);
      cv.rectangle(
        img,
        cv.Rect(8, 8, boxW, boxH),
        cv.Scalar(20, 20, 20),
        thickness: -1,
      );
      cv.rectangle(
        img,
        cv.Rect(8, 8, boxW, boxH),
        cv.Scalar(200, 200, 200),
        thickness: lineThin,
      );
      final dotR = (7 * scaleFactor).round();
      final y1 = 8 + (boxH * 0.34).round();
      final y2 = 8 + (boxH * 0.74).round();
      final xDot = 8 + (20 * scaleFactor).round();
      final xText = 8 + (36 * scaleFactor).round();
      final seriesTag = seriesNumber != null ? ' (Loat $seriesNumber)' : '';
      cv.circle(img, cv.Point(xDot, y1), dotR, colorNewRed, thickness: -1);
      cv.putText(
        img,
        'DO: Lo moi$seriesTag',
        cv.Point(xText, y1 + (5 * scaleFactor).round()),
        cv.FONT_HERSHEY_SIMPLEX,
        fontScale * 0.8,
        cv.Scalar(255, 255, 255),
        thickness: lineThin,
      );
      cv.circle(img, cv.Point(xDot, y2), dotR, colorOldYellow, thickness: -1);
      cv.putText(
        img,
        'VANG: Lo cu (${previousHoles.length})',
        cv.Point(xText, y2 + (5 * scaleFactor).round()),
        cv.FONT_HERSHEY_SIMPLEX,
        fontScale * 0.8,
        cv.Scalar(255, 255, 255),
        thickness: lineThin,
      );

      return VisionImageIo.encodeJpeg(img, jpegQuality);
    } finally {
      scope.dispose();
    }
  }
}
