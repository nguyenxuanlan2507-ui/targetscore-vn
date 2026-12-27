/// Lỗi nghiệp vụ có thông điệp tiếng Việt, hiển thị trực tiếp cho người dùng.
abstract class AppFailure implements Exception {
  const AppFailure(this.message, {this.cause});

  /// Thông điệp tiếng Việt thân thiện với người dùng.
  final String message;

  /// Nguyên nhân kỹ thuật gốc (nếu có) — dùng để ghi log, không hiển thị.
  final Object? cause;

  @override
  String toString() => '$runtimeType: $message';
}

/// File JSON mẫu bia sai định dạng hoặc giá trị không hợp lệ.
class TemplateFormatException extends AppFailure {
  const TemplateFormatException(super.message, {super.cause});
}

/// Lỗi truy cập cơ sở dữ liệu cục bộ hoặc dữ liệu không tồn tại.
class StorageFailure extends AppFailure {
  const StorageFailure(super.message, {super.cause});
}

/// Không đọc / giải mã được file ảnh (hỏng, định dạng lạ, rỗng).
class ImageDecodeFailure extends AppFailure {
  const ImageDecodeFailure(super.message, {super.cause});
}

/// Không tìm thấy 4 góc tờ bia — cần người dùng kéo 4 góc bằng tay.
class CornersNotFoundFailure extends AppFailure {
  const CornersNotFoundFailure(super.message, {this.imageRole, super.cause});

  /// `before` hoặc `after` để UI biết cần chỉnh góc ở ảnh nào.
  final String? imageRole;
}

/// Bộ phát hiện AI chưa có file model hoặc model không hợp lệ.
class ModelNotAvailableFailure extends AppFailure {
  const ModelNotAvailableFailure(super.message, {super.cause});
}

/// Lỗi trong quá trình xử lý ảnh (thiếu RAM, lỗi OpenCV...).
class ProcessingFailure extends AppFailure {
  const ProcessingFailure(super.message, {super.cause});
}

/// Tham số đầu vào của phép tính không hợp lệ (cự ly, đường kính đạn...).
class InvalidInputFailure extends AppFailure {
  const InvalidInputFailure(super.message, {super.cause});
}
