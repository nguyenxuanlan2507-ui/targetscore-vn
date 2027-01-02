import 'dart:math' as math;

import 'package:opencv_dart/opencv_dart.dart' as cv;

import 'mat_scope.dart';
import 'pipeline_options.dart';

/// Bước 4: chuẩn hoá chiếu sáng cục bộ & tạo ảnh hiệu đa kênh có kháng lệch biên.
///
/// Cải tiến thuật toán:
///  1. Trường tỷ số sáng cục bộ ở tỷ lệ 1/4 bám sát cạnh bóng đổ cứng tốt hơn.
///  2. Sai khác bao hình thái 3×3 (Morphological Envelope Differencing): triệt
///     tiêu quầng giả do sai số đăng ký ±1 px dọc theo vạch đen, chữ số và mép
///     lỗ đạn cũ mà vẫn giữ nguyên lõi lỗ đạn mới.
///  3. Kết hợp độ chênh độ sáng + độ chênh sắc độ cực đại giữa 3 kênh B/G/R
///     để nổi bật lỗ đạn ngay cả trên bia quân sự nền xanh ô-liu (Bia 4, 7, 8).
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

      // 1. Trường tỷ số sáng cục bộ giữa ảnh SAU và TRƯỚC ở tỷ lệ 1/4.
      const ds = 4;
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
          (options.illuminationSigmaMm * pxPerMm / ds).clamp(3.0, 26.0);
      final blurB = local.add(cv.gaussianBlur(smallBF, (0, 0), sigmaSmall));
      final blurA = local.add(cv.gaussianBlur(smallAF, (0, 0), sigmaSmall));

      final bias = local.add(
        cv.Mat.fromScalar(sh, sw, cv.MatType.CV_32FC3, cv.Scalar.all(20.0)),
      );
      final num = local.add(cv.add(blurA, bias));
      final den = local.add(cv.add(blurB, bias));
      final gainSmall = local.add(cv.divide(num, den));

      final loBound = local.add(
        cv.Mat.fromScalar(sh, sw, cv.MatType.CV_32FC3, cv.Scalar.all(0.30)),
      );
      final hiBound = local.add(
        cv.Mat.fromScalar(sh, sw, cv.MatType.CV_32FC3, cv.Scalar.all(2.8)),
      );
      cv.max(gainSmall, loBound, dst: gainSmall);
      cv.min(gainSmall, hiBound, dst: gainSmall);

      final gainFull = local.add(
        cv.resize(gainSmall, (w, h), interpolation: cv.INTER_LINEAR),
      );
      final baseF = local.add(baselineAlignedBgr.convertTo(cv.MatType.CV_32FC3));
      final relitF = local.add(cv.multiply(baseF, gainFull));
      final relit = local.add(relitF.convertTo(cv.MatType.CV_8UC3));

      // 2. Sai khác bao hình thái 3×3 (triệt tiêu viền giả ±1 px quanh vạch
      // vòng điểm & mép lỗ cũ trong chuỗi 10 loạt).
      final k3 = local.add(cv.getStructuringElement(cv.MORPH_RECT, (3, 3)));
      final relitMin = local.add(cv.erode(relit, k3));
      final relitMax = local.add(cv.dilate(relit, k3));
      final over = local.add(cv.subtract(afterRectifiedBgr, relitMax));
      final under = local.add(cv.subtract(relitMin, afterRectifiedBgr));
      final envDiffBgr = local.add(cv.max(over, under));

      // 3. Kết hợp độ chênh độ sáng (xám) + độ chênh cực đại giữa 3 kênh B/G/R
      // để không bỏ sót lỗ đạn khi độ sáng nền xanh bia gần bằng tấm lót carton.
      final diffLuma = local.add(cv.cvtColor(envDiffBgr, cv.COLOR_BGR2GRAY));
      final channels = local.add(cv.split(envDiffBgr));
      final maxBG = local.add(cv.max(channels[0], channels[1]));
      final maxCh = local.add(cv.max(maxBG, channels[2]));
      final diffGray = local.add(
        cv.addWeighted(diffLuma, 0.55, maxCh, 0.45, 0.0),
      );

      // 4. Làm mịn nhẹ ~0.35 mm để dập nhiễu hạt JPEG.
      final sigmaSmooth = (options.diffSmoothSigmaMm * pxPerMm).clamp(0.8, 2.2);
      final diffSmooth = scope.add(
        cv.gaussianBlur(diffGray, (0, 0), sigmaSmooth),
      );

      // 5. Mặt nạ hợp lệ: trong vùng đăng ký VÀ lùi khỏi 4 mép tờ giấy.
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
