import 'dart:math' as math;

import 'package:opencv_dart/opencv_dart.dart' as cv;

import 'mat_scope.dart';
import 'pipeline_options.dart';

/// Bước 4: chuẩn hoá chiếu sáng cục bộ & tạo ảnh hiệu có mặt nạ (tối ưu tốc độ).
class IlluminationDiff {
  const IlluminationDiff._();

  static ({cv.Mat diffGray, cv.Mat validMask}) compute({
    required cv.Mat baselineAlignedBgr,
    required cv.Mat afterRectifiedBgr,
    required cv.Mat registrationMask,
    required double pxPerMm,
    required PipelineOptions options,
    required MatScope scope,
  }) {
    final local = MatScope();
    try {
      final h = afterRectifiedBgr.rows;
      final w = afterRectifiedBgr.cols;

      // 1. Ước lượng trường tỷ số sáng giữa ảnh SAU và TRƯỚC trên bản 1/8
      // để khử bóng mây, dốc sáng và sai khác phơi sáng mà chỉ tốn ~30 ms.
      const ds = 8;
      final sw = math.max(32, w ~/ ds);
      final sh = math.max(32, h ~/ ds);
      final smallB = local.add(
        cv.resize(baselineAlignedBgr, (sw, sh), interpolation: cv.INTER_AREA),
      );
      final smallA = local.add(
        cv.resize(afterRectifiedBgr, (sw, sh), interpolation: cv.INTER_AREA),
      );
      final smallBF = local.add(smallB.convertTo(cv.MatType.CV_32FC3));
      final smallAF = local.add(smallA.convertTo(cv.MatType.CV_32FC3));

      final sigmaSmall =
          (options.illuminationSigmaMm * pxPerMm / ds).clamp(2.5, 18.0);
      final blurB = local.add(cv.gaussianBlur(smallBF, (0, 0), sigmaSmall));
      final blurA = local.add(cv.gaussianBlur(smallAF, (0, 0), sigmaSmall));

      final bias = local.add(
        cv.Mat.fromScalar(sh, sw, cv.MatType.CV_32FC3, cv.Scalar.all(20.0)),
      );
      final num = local.add(cv.add(blurA, bias));
      final den = local.add(cv.add(blurB, bias));
      final gainSmall = local.add(cv.divide(num, den));

      final loBound = local.add(
        cv.Mat.fromScalar(sh, sw, cv.MatType.CV_32FC3, cv.Scalar.all(0.35)),
      );
      final hiBound = local.add(
        cv.Mat.fromScalar(sh, sw, cv.MatType.CV_32FC3, cv.Scalar.all(2.5)),
      );
      cv.max(gainSmall, loBound, dst: gainSmall);
      cv.min(gainSmall, hiBound, dst: gainSmall);

      final gainFull = local.add(
        cv.resize(gainSmall, (w, h), interpolation: cv.INTER_LINEAR),
      );
      final baseF = local.add(baselineAlignedBgr.convertTo(cv.MatType.CV_32FC3));
      final relitF = local.add(cv.multiply(baseF, gainFull));
      final relit = local.add(relitF.convertTo(cv.MatType.CV_8UC3));

      // 2. Sai khác 3 kênh BGR -> xám.
      final diffBgr = local.add(cv.absDiff(afterRectifiedBgr, relit));
      final diffGray = local.add(cv.cvtColor(diffBgr, cv.COLOR_BGR2GRAY));

      // 3. Làm mịn nhẹ ~0.35 mm để dập nhiễu hạt JPEG.
      final sigmaSmooth = (options.diffSmoothSigmaMm * pxPerMm).clamp(0.8, 2.2);
      final diffSmooth = scope.add(
        cv.gaussianBlur(diffGray, (0, 0), sigmaSmooth),
      );

      // 4. Mặt nạ hợp lệ: trong vùng đăng ký VÀ lùi khỏi 4 mép tờ giấy.
      final validMask = scope.add(registrationMask.clone());
      final marginPx = (options.edgeMarginMm * pxPerMm).round();
      if (marginPx > 0 &&
          2 * marginPx < validMask.rows &&
          2 * marginPx < validMask.cols) {
        final inner = local.add(
          cv.Mat.zeros(validMask.rows, validMask.cols, cv.MatType.CV_8UC1),
        );
        final roi = inner.region(
          cv.Rect(
            marginPx,
            marginPx,
            validMask.cols - 2 * marginPx,
            validMask.rows - 2 * marginPx,
          ),
        );
        roi.setTo(cv.Scalar.all(255));
        roi.dispose();
        cv.bitwiseAND(validMask, inner, dst: validMask);
      }

      final masked = scope.add(
        cv.Mat.zeros(diffSmooth.rows, diffSmooth.cols, cv.MatType.CV_8UC1),
      );
      diffSmooth.copyTo(masked, mask: validMask);
      scope.release(diffSmooth);

      return (diffGray: masked, validMask: validMask);
    } finally {
      local.dispose();
    }
  }
}
