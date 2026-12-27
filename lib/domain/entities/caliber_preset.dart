/// Cỡ đạn (đường kính đầu đạn) — dùng để tính bán kính lỗ đạn khi chấm liếm
/// vạch và lọc kích thước vật lý của ứng viên lỗ đạn.
class CaliberPreset {
  const CaliberPreset({
    required this.id,
    required this.name,
    required this.diameterMm,
    this.isCustom = false,
  });

  final String id;
  final String name;

  /// Đường kính đầu đạn (mm).
  final double diameterMm;
  final bool isCustom;

  double get radiusMm => diameterMm / 2;

  /// Tạo cỡ đạn tuỳ chỉnh do người dùng nhập.
  factory CaliberPreset.custom(double diameterMm) => CaliberPreset(
        id: 'custom',
        name: 'Tuỳ chỉnh ${diameterMm.toStringAsFixed(2)} mm',
        diameterMm: diameterMm,
        isCustom: true,
      );
}
