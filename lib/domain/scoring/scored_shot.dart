import '../entities/bullet_hole.dart';

/// Kết quả chấm điểm một viên đạn.
class ScoredShot {
  const ScoredShot({
    required this.number,
    required this.hole,
    required this.score,
    required this.centerScore,
    required this.zoneLabel,
    required this.isInnerTen,
    required this.isLineBreaker,
    required this.isNearBoundary,
    required this.distanceFromOriginMm,
  });

  /// Số thứ tự viên (bắt đầu từ 1) theo thứ tự trong danh sách lỗ.
  final int number;
  final BulletHole hole;

  /// Điểm chính thức theo luật chấm đang áp dụng.
  final int score;

  /// Điểm nếu chỉ tính theo tâm lỗ đạn (để đối chiếu).
  final int centerScore;

  /// Nhãn vùng điểm trúng (null nếu trượt).
  final String? zoneLabel;

  /// Trúng vùng tâm phụ X / 10* theo luật đang áp dụng.
  final bool isInnerTen;

  /// Đạn liếm vạch: mép lỗ đạn chạm vạch nên được điểm cao hơn điểm tính theo
  /// tâm (chỉ có khi tính liếm vạch).
  final bool isLineBreaker;

  /// Đạn sát biên: dịch tâm trong ngưỡng sai số đo thì điểm sẽ đổi — cần người
  /// chấm kiểm tra kỹ.
  final bool isNearBoundary;

  /// Khoảng cách từ tâm lỗ đạn tới gốc bia (mm).
  final double distanceFromOriginMm;

  bool get isMiss => score == 0;
}
