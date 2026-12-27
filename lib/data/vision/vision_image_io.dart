import 'dart:typed_data';

import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../core/error/app_failure.dart';
import '../../domain/detection/planar_image.dart';
import 'mat_scope.dart';

/// Ảnh đã giải mã (BGR) kèm hệ số thu nhỏ so với ảnh gốc.
class DecodedImage {
  const DecodedImage({
    required this.mat,
    required this.scale,
    required this.originalWidth,
    required this.originalHeight,
  });

  final cv.Mat mat;

  /// Tỷ lệ ảnh đã dùng / ảnh gốc (≤ 1).
  final double scale;
  final int originalWidth;
  final int originalHeight;
}

class VisionImageIo {
  const VisionImageIo._();

  /// Giải mã [bytes] thành Mat BGR, thu nhỏ nếu cạnh dài > [maxSidePx].
  /// Mat trả về đã được đăng ký trong [scope].
  static DecodedImage decode(
    Uint8List bytes,
    int maxSidePx,
    MatScope scope, {
    required String roleLabel,
  }) {
    if (bytes.isEmpty) {
      throw ImageDecodeFailure('Ảnh $roleLabel rỗng hoặc không đọc được.');
    }
    cv.Mat full;
    try {
      full = scope.add(cv.imdecode(bytes, cv.IMREAD_COLOR));
    } catch (e) {
      throw ImageDecodeFailure(
        'Không giải mã được ảnh $roleLabel (file hỏng hoặc không phải ảnh).',
        cause: e,
      );
    }
    if (full.isEmpty || full.cols < 2 || full.rows < 2) {
      throw ImageDecodeFailure(
        'Không giải mã được ảnh $roleLabel (file hỏng hoặc không phải ảnh).',
      );
    }
    final w = full.cols;
    final h = full.rows;
    final longSide = w > h ? w : h;
    if (longSide <= maxSidePx) {
      return DecodedImage(
        mat: full,
        scale: 1.0,
        originalWidth: w,
        originalHeight: h,
      );
    }
    final scale = maxSidePx / longSide;
    final small = scope.add(
      cv.resize(
        full,
        ((w * scale).round(), (h * scale).round()),
        interpolation: cv.INTER_AREA,
      ),
    );
    // Giải phóng ngay bản đầy đủ để hạ đỉnh RAM.
    scope.release(full);
    return DecodedImage(
      mat: small,
      scale: scale,
      originalWidth: w,
      originalHeight: h,
    );
  }

  /// Chuyển Mat 8-bit (1 hoặc 3 kênh) sang [PlanarImage] (sao chép dữ liệu).
  static PlanarImage toPlanar(cv.Mat mat) {
    if (mat.channels != 1 && mat.channels != 3) {
      throw ArgumentError('Chỉ hỗ trợ ảnh 1 hoặc 3 kênh.');
    }
    final continuous = mat.isContinuous ? mat : mat.clone();
    final data = Uint8List.fromList(continuous.data);
    if (!identical(continuous, mat)) continuous.dispose();
    return PlanarImage(
      width: mat.cols,
      height: mat.rows,
      channels: mat.channels,
      data: data,
    );
  }

  /// Dựng Mat từ [PlanarImage] (đăng ký trong [scope]).
  static cv.Mat fromPlanar(PlanarImage image, MatScope scope) {
    final type =
        image.channels == 1 ? cv.MatType.CV_8UC1 : cv.MatType.CV_8UC3;
    return scope.add(
      cv.Mat.fromList(image.height, image.width, type, image.data),
    );
  }

  static Uint8List encodeJpeg(cv.Mat mat, int quality) {
    final params = cv.VecI32.fromList([cv.IMWRITE_JPEG_QUALITY, quality]);
    try {
      final (ok, bytes) = cv.imencode('.jpg', mat, params: params);
      if (!ok) {
        throw const ProcessingFailure('Không mã hoá được ảnh kết quả.');
      }
      return Uint8List.fromList(bytes);
    } finally {
      params.dispose();
    }
  }
}
