import 'dart:math' as math;

import '../../core/geometry/point2d.dart';

/// Thống kê độ chụm của một nhóm lỗ đạn (theo tâm lỗ).
class GroupStatistics {
  const GroupStatistics({
    required this.shotCount,
    required this.mpi,
    required this.extremeSpreadMm,
    required this.meanRadiusMm,
    this.horizontalSpreadMm = 0,
    this.verticalSpreadMm = 0,
    this.radialStdDevMm = 0,
    this.spreadPair,
  });

  final int shotCount;

  /// Điểm chạm trung bình (Mean Point of Impact), mm, hệ toạ độ bia.
  final Point2D mpi;

  /// Extreme Spread: khoảng cách lớn nhất giữa hai TÂM lỗ đạn (mm).
  /// Bằng 0 khi chỉ có 1 viên.
  final double extremeSpreadMm;

  /// Bán kính trung bình: khoảng cách trung bình từ tâm lỗ tới MPI (mm).
  final double meanRadiusMm;

  /// Độ tản ngang (ΔX = max X - min X, mm) — hỗ trợ phân tích bóp cò / gió ngang.
  final double horizontalSpreadMm;

  /// Độ tản dọc (ΔY = max Y - min Y, mm) — hỗ trợ phân tích nhịp thở / điểm ngắm.
  final double verticalSpreadMm;

  /// Độ lệch chuẩn bán kính (RMS radial dispersion quanh MPI, mm).
  final double radialStdDevMm;

  /// Chỉ số (trong danh sách đầu vào) của cặp lỗ xa nhau nhất.
  final (int, int)? spreadPair;

  /// Extreme Spread tính mép-ngoài-mép (cộng đường kính đầu đạn) — cách đo
  /// bằng thước kẹp trên bia thật.
  double extremeSpreadOuterMm(double caliberMm) =>
      shotCount < 2 ? caliberMm : extremeSpreadMm + caliberMm;

  /// Tính thống kê; trả về `null` nếu danh sách rỗng.
  static GroupStatistics? compute(List<Point2D> centers) {
    if (centers.isEmpty) return null;

    var sumX = 0.0;
    var sumY = 0.0;
    var minX = centers.first.x;
    var maxX = centers.first.x;
    var minY = centers.first.y;
    var maxY = centers.first.y;
    for (final c in centers) {
      sumX += c.x;
      sumY += c.y;
      if (c.x < minX) minX = c.x;
      if (c.x > maxX) maxX = c.x;
      if (c.y < minY) minY = c.y;
      if (c.y > maxY) maxY = c.y;
    }
    final mpi = Point2D(sumX / centers.length, sumY / centers.length);

    var spread = 0.0;
    (int, int)? pair;
    for (var i = 0; i < centers.length; i++) {
      for (var j = i + 1; j < centers.length; j++) {
        final d = centers[i].distanceTo(centers[j]);
        if (d > spread) {
          spread = d;
          pair = (i, j);
        }
      }
    }

    var radiusSum = 0.0;
    var radiusSqSum = 0.0;
    for (final c in centers) {
      final dx = c.x - mpi.x;
      final dy = c.y - mpi.y;
      final r2 = dx * dx + dy * dy;
      radiusSum += math.sqrt(r2);
      radiusSqSum += r2;
    }

    return GroupStatistics(
      shotCount: centers.length,
      mpi: mpi,
      extremeSpreadMm: spread,
      meanRadiusMm: radiusSum / centers.length,
      horizontalSpreadMm: maxX - minX,
      verticalSpreadMm: maxY - minY,
      radialStdDevMm: math.sqrt(radiusSqSum / centers.length),
      spreadPair: pair,
    );
  }
}
