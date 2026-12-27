import 'dart:math' as math;

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../core/geometry/point2d.dart';
import '../../domain/entities/target_template.dart';
import 'mat_scope.dart';
import 'pipeline_options.dart';

/// Quy ước chuyển đổi giữa toạ độ pixel ảnh nắn phẳng và toạ độ bia (mm).
///
/// Ảnh nắn phẳng có kích thước `widthPx × heightPx` ứng đúng tờ giấy bia
/// `template.widthMm × template.heightMm`.
class TargetCoordinateMapper {
  const TargetCoordinateMapper({
    required this.template,
    required this.widthPx,
    required this.heightPx,
    required this.pxPerMm,
  });

  final TargetTemplate template;
  final int widthPx;
  final int heightPx;
  final double pxPerMm;

  /// Chuyển từ pixel (x phải, y xuống, gốc góc trên-trái) sang toạ độ bia
  /// (mm, x phải, y LÊN, gốc tại điểm ngắm).
  Point2D pixelToTargetMm(double xPx, double yPx) {
    final centerPxX = widthPx / 2.0 + template.originOffsetMm.x * pxPerMm;
    final centerPxY = heightPx / 2.0 - template.originOffsetMm.y * pxPerMm;
    return Point2D(
      (xPx - centerPxX) / pxPerMm,
      (centerPxY - yPx) / pxPerMm,
    );
  }

  /// Chuyển từ toạ độ bia (mm) sang pixel trên ảnh nắn phẳng.
  Point2D targetMmToPixel(Point2D mm) {
    final centerPxX = widthPx / 2.0 + template.originOffsetMm.x * pxPerMm;
    final centerPxY = heightPx / 2.0 - template.originOffsetMm.y * pxPerMm;
    return Point2D(
      centerPxX + mm.x * pxPerMm,
      centerPxY - mm.y * pxPerMm,
    );
  }
}

/// Bước 2: nắn phẳng phối cảnh (Homography) đưa tờ bia về mặt phẳng 2D chuẩn.
class PerspectiveRectifier {
  const PerspectiveRectifier._();

  static TargetCoordinateMapper planGeometry(
    TargetTemplate template,
    PipelineOptions options,
  ) {
    final maxSideMm = math.max(template.widthMm, template.heightMm);
    final pxPerMm = math.min(
      options.maxPxPerMm,
      options.maxRectifiedSidePx / maxSideMm,
    );
    return TargetCoordinateMapper(
      template: template,
      widthPx: (template.widthMm * pxPerMm).round(),
      heightPx: (template.heightMm * pxPerMm).round(),
      pxPerMm: pxPerMm,
    );
  }

  /// Trả về ảnh nắn phẳng đã đăng ký trong [scope].
  static cv.Mat rectify({
    required cv.Mat srcBgr,
    required List<Point2D> cornersPx,
    required TargetCoordinateMapper geometry,
    required MatScope scope,
  }) {
    final srcVec = scope.add(
      cv.VecPoint2f.fromList([
        for (final p in cornersPx) cv.Point2f(p.x, p.y),
      ]),
    );
    final w = geometry.widthPx.toDouble();
    final h = geometry.heightPx.toDouble();
    final dstVec = scope.add(
      cv.VecPoint2f.fromList([
        cv.Point2f(0, 0),
        cv.Point2f(w, 0),
        cv.Point2f(w, h),
        cv.Point2f(0, h),
      ]),
    );
    final matrix = scope.add(cv.getPerspectiveTransform2f(srcVec, dstVec));
    return scope.add(
      cv.warpPerspective(
        srcBgr,
        matrix,
        (geometry.widthPx, geometry.heightPx),
        flags: cv.INTER_LINEAR,
        borderMode: cv.BORDER_REPLICATE,
      ),
    );
  }
}
