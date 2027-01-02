import '../../core/geometry/point2d.dart';
import 'enums.dart';

/// Một lỗ đạn đã được xác định trên mặt phẳng bia (đã nắn phẳng).
///
/// Toạ độ [center] tính bằng mm theo hệ toạ độ bia (gốc tại tâm vòng 10,
/// x sang phải, y hướng lên).
class BulletHole {
  const BulletHole({
    required this.id,
    required this.center,
    this.confidence = 1.0,
    this.source = HoleSource.auto,
    this.flags = const {},
    this.areaMm2,
    this.axisAngleRad,
    this.axisLengthMm,
  });

  /// Mã định danh ổn định (để UI chỉnh sửa / kéo thả).
  final String id;
  final Point2D center;

  /// Độ tin cậy 0..1 do bộ phát hiện trả về. Lỗ thêm thủ công = 1.0.
  final double confidence;
  final HoleSource source;
  final Set<HoleFlag> flags;

  /// Diện tích vùng ứng viên (mm²) nếu bộ phát hiện cung cấp.
  final double? areaMm2;

  /// Hướng trục dài của vùng chồng lỗ (radian, hệ toạ độ bia y hướng lên)
  /// giúp nút "Tách làm 2 lỗ" tách đúng phương vết rách thực tế.
  final double? axisAngleRad;

  /// Khoảng cách đỉnh hoặc chiều dài trục dài của vùng chồng lỗ (mm).
  final double? axisLengthMm;

  double get xMm => center.x;
  double get yMm => center.y;

  bool get isSuspectedOverlap => flags.contains(HoleFlag.suspectedOverlap);
  bool get isNearPreviousHole => flags.contains(HoleFlag.nearPreviousHole);

  BulletHole copyWith({
    Point2D? center,
    double? confidence,
    HoleSource? source,
    Set<HoleFlag>? flags,
    double? areaMm2,
    double? axisAngleRad,
    double? axisLengthMm,
  }) {
    return BulletHole(
      id: id,
      center: center ?? this.center,
      confidence: confidence ?? this.confidence,
      source: source ?? this.source,
      flags: flags ?? this.flags,
      areaMm2: areaMm2 ?? this.areaMm2,
      axisAngleRad: axisAngleRad ?? this.axisAngleRad,
      axisLengthMm: axisLengthMm ?? this.axisLengthMm,
    );
  }

  @override
  String toString() => 'BulletHole($id, $center)';
}
