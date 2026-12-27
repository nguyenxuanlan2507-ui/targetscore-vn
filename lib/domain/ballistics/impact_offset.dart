import '../../core/geometry/point2d.dart';
import '../entities/enums.dart';

/// Độ lệch của điểm chạm trung bình (MPI) so với tâm bia, kèm hướng.
class ImpactOffset {
  const ImpactOffset({
    required this.horizontalMm,
    required this.verticalMm,
  });

  /// Từ MPI: x dương = lệch PHẢI.
  factory ImpactOffset.fromMpi(Point2D mpi) =>
      ImpactOffset(horizontalMm: mpi.x, verticalMm: mpi.y);

  /// Dương = lệch phải, âm = lệch trái (mm).
  final double horizontalMm;

  /// Dương = lệch cao, âm = lệch thấp (mm).
  final double verticalMm;

  /// Ngưỡng coi là "đúng tâm" (mm).
  static const double _centeredThresholdMm = 1e-6;

  HorizontalDirection get horizontalDirection {
    if (horizontalMm.abs() < _centeredThresholdMm) {
      return HorizontalDirection.centered;
    }
    return horizontalMm > 0
        ? HorizontalDirection.right
        : HorizontalDirection.left;
  }

  VerticalDirection get verticalDirection {
    if (verticalMm.abs() < _centeredThresholdMm) {
      return VerticalDirection.centered;
    }
    return verticalMm > 0 ? VerticalDirection.high : VerticalDirection.low;
  }

  double get horizontalAbsMm => horizontalMm.abs();
  double get verticalAbsMm => verticalMm.abs();

  /// Độ lệch tổng hợp từ tâm (mm).
  double get radialMm => Point2D(horizontalMm, verticalMm).norm;
}
