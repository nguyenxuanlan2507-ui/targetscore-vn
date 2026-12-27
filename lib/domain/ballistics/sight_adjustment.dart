import '../../core/error/app_failure.dart';
import '../../core/geometry/point2d.dart';
import '../entities/enums.dart';
import 'angular_units.dart';

/// Thông số bước chỉnh (click) của thước ngắm / ống ngắm do người dùng nhập.
class SightClickSpec {
  const SightClickSpec({required this.unit, required this.valuePerClick});

  /// Ví dụ `0.1 MIL/click` → (mil, 0.1); `1/4 MOA/click` → (moa, 0.25);
  /// `1 cm/100m` → (cmPer100m, 1).
  final ClickUnit unit;
  final double valuePerClick;

  /// Độ dịch điểm chạm (mm) tương ứng 1 click tại cự ly [distanceM].
  double clickSizeMm(double distanceM) {
    if (!valuePerClick.isFinite || valuePerClick <= 0) {
      throw const InvalidInputFailure('Giá trị mỗi click phải là số dương.');
    }
    switch (unit) {
      case ClickUnit.mil:
        return AngularUnits.milToMm(valuePerClick, distanceM);
      case ClickUnit.moa:
        return AngularUnits.moaToMm(valuePerClick, distanceM);
      case ClickUnit.cmPer100m:
        // Giá trị cm tại 100 m, tỷ lệ tuyến tính theo cự ly.
        AngularUnits.mmPerMil(distanceM); // kiểm tra cự ly hợp lệ
        return valuePerClick * 10.0 * distanceM / 100.0;
    }
  }
}

/// Gợi ý chỉnh thước ngắm để đưa MPI về tâm (NGƯỢC hướng lệch).
///
/// Chỉ mang tính tham khảo huấn luyện, xem [disclaimerVi].
class SightCorrection {
  const SightCorrection({
    required this.windageClicks,
    required this.elevationClicks,
    required this.windageDirection,
    required this.elevationDirection,
  });

  /// Số click ngang (luôn ≥ 0), chưa làm tròn.
  final double windageClicks;

  /// Số click dọc (luôn ≥ 0), chưa làm tròn.
  final double elevationClicks;

  /// Hướng cần chỉnh điểm chạm: `left` / `right` / `centered`.
  final HorizontalDirection windageDirection;

  /// Hướng cần chỉnh điểm chạm: `high` = nâng điểm chạm lên,
  /// `low` = hạ điểm chạm xuống.
  final VerticalDirection elevationDirection;

  int get windageClicksRounded => windageClicks.round();
  int get elevationClicksRounded => elevationClicks.round();

  static const String disclaimerVi = 'Thông số tham khảo huấn luyện';

  /// Tính số click cần chỉnh để dời MPI về tâm bia.
  ///
  /// MPI lệch phải → chỉnh điểm chạm sang trái; MPI cao → hạ điểm chạm xuống.
  static SightCorrection compute({
    required Point2D mpi,
    required double distanceM,
    required SightClickSpec spec,
  }) {
    final clickMm = spec.clickSizeMm(distanceM);
    final offset = mpi;

    HorizontalDirection windage;
    if (offset.x.abs() < 1e-9) {
      windage = HorizontalDirection.centered;
    } else {
      windage =
          offset.x > 0 ? HorizontalDirection.left : HorizontalDirection.right;
    }

    VerticalDirection elevation;
    if (offset.y.abs() < 1e-9) {
      elevation = VerticalDirection.centered;
    } else {
      elevation = offset.y > 0 ? VerticalDirection.low : VerticalDirection.high;
    }

    return SightCorrection(
      windageClicks: offset.x.abs() / clickMm,
      elevationClicks: offset.y.abs() / clickMm,
      windageDirection: windage,
      elevationDirection: elevation,
    );
  }
}
