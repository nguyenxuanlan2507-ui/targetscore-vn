import 'dart:math' as math;

/// Điểm 2D trên mặt phẳng bia, đơn vị milimét (mm).
///
/// Quy ước hệ toạ độ bia: gốc `(0, 0)` tại tâm vòng 10 (hoặc điểm ngắm của
/// mẫu bia), trục x dương hướng sang PHẢI, trục y dương hướng LÊN TRÊN.
/// Khi vẽ lên màn hình (y hướng xuống) cần đảo dấu y.
class Point2D {
  const Point2D(this.x, this.y);

  static const Point2D origin = Point2D(0, 0);

  final double x;
  final double y;

  double distanceTo(Point2D other) {
    final dx = x - other.x;
    final dy = y - other.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  double get norm => math.sqrt(x * x + y * y);

  Point2D operator +(Point2D other) => Point2D(x + other.x, y + other.y);

  Point2D operator -(Point2D other) => Point2D(x - other.x, y - other.y);

  Point2D operator *(double factor) => Point2D(x * factor, y * factor);

  Point2D operator /(double divisor) => Point2D(x / divisor, y / divisor);

  @override
  bool operator ==(Object other) =>
      other is Point2D && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'Point2D($x, $y)';
}
