import '../../core/error/app_failure.dart';

/// Quy đổi giữa khoảng lệch tuyến tính (mm) và đơn vị góc MIL / MOA.
///
/// Công thức theo yêu cầu huấn luyện:
///  * 1 MIL = 10 cm tại 100 m  (⇒ 1 MIL = `cự ly (m)` mm).
///  * 1 MOA ≈ 2,9089 cm tại 100 m, tỷ lệ tuyến tính theo cự ly.
class AngularUnits {
  const AngularUnits._();

  /// Kích thước 1 MIL tại 100 m (mm).
  static const double mmPerMilAt100m = 100.0;

  /// Kích thước 1 MOA tại 100 m (mm) — 2,9089 cm.
  static const double mmPerMoaAt100m = 29.089;

  static void _validateDistance(double distanceM) {
    if (!distanceM.isFinite || distanceM <= 0) {
      throw const InvalidInputFailure('Cự ly bắn phải là số dương (mét).');
    }
  }

  /// Kích thước (mm) của 1 MIL tại cự ly [distanceM].
  static double mmPerMil(double distanceM) {
    _validateDistance(distanceM);
    return mmPerMilAt100m * distanceM / 100.0;
  }

  /// Kích thước (mm) của 1 MOA tại cự ly [distanceM].
  static double mmPerMoa(double distanceM) {
    _validateDistance(distanceM);
    return mmPerMoaAt100m * distanceM / 100.0;
  }

  static double mmToMil(double mm, double distanceM) =>
      mm / mmPerMil(distanceM);

  static double mmToMoa(double mm, double distanceM) =>
      mm / mmPerMoa(distanceM);

  static double milToMm(double mil, double distanceM) =>
      mil * mmPerMil(distanceM);

  static double moaToMm(double moa, double distanceM) =>
      moa * mmPerMoa(distanceM);
}
