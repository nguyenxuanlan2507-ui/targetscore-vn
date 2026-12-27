import 'detection_models.dart';

/// Giao diện trừu tượng của bộ phát hiện lỗ đạn (pluggable).
///
/// Cài đặt hiện có:
///  * `CvBulletHoleDetector`  — thị giác máy tính cổ điển (chạy thật, mặc định).
///  * `TfliteBulletHoleDetector` — adapter YOLO `.tflite`; chỉ hoạt động khi
///    người dùng cung cấp file model do chính họ huấn luyện.
abstract class BulletHoleDetector {
  /// Mã định danh bộ phát hiện (lưu cùng kết quả để truy vết).
  String get id;

  /// Tên hiển thị tiếng Việt.
  String get displayName;

  /// `true` nếu bắt buộc phải có ảnh baseline (phương pháp so sánh trước/sau).
  bool get requiresBaseline;

  /// Phát hiện các ứng viên lỗ đạn. Ném `AppFailure` (thông điệp tiếng Việt)
  /// nếu không chạy được, ví dụ thiếu file model.
  Future<List<DetectedHole>> detect(DetectionInput input);

  /// Giải phóng tài nguyên native (interpreter, buffer...).
  void dispose();
}
