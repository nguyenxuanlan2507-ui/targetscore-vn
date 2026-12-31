/// Luật chấm điểm cho từng viên đạn.
enum ScoringRule {
  /// Mép lỗ đạn chạm vạch phân vùng điểm cao hơn thì tính điểm cao hơn
  /// ("liếm vạch" — inward gauging).
  inwardGauging('INWARD_GAUGING', 'Tính liếm vạch (Inward Gauging)'),

  /// Chỉ tính theo toạ độ tâm lỗ đạn.
  centerOnly('CENTER_ONLY', 'Chỉ tính theo tâm lỗ đạn');

  const ScoringRule(this.jsonValue, this.labelVi);

  final String jsonValue;
  final String labelVi;

  static ScoringRule fromJsonValue(String value) {
    for (final rule in ScoringRule.values) {
      if (rule.jsonValue == value) return rule;
    }
    throw ArgumentError.value(value, 'value', 'Luật chấm điểm không hợp lệ');
  }
}

/// Loại mẫu bia.
enum TargetKind {
  concentric('CONCENTRIC'),
  polygon('POLYGON');

  const TargetKind(this.jsonValue);

  final String jsonValue;
}

/// Nguồn gốc của một lỗ đạn trong danh sách kết quả.
enum HoleSource {
  /// Do bộ phát hiện tự động tìm ra.
  auto('AUTO'),

  /// Do người chấm thêm / di chuyển / tách thủ công.
  manual('MANUAL');

  const HoleSource(this.dbValue);

  final String dbValue;

  static HoleSource fromDbValue(String value) =>
      HoleSource.values.firstWhere((e) => e.dbValue == value,
          orElse: () => HoleSource.auto);
}

/// Cờ cảnh báo gắn với lỗ đạn.
enum HoleFlag {
  /// Nghi vấn chồng lỗ / rách gộp: diện tích lớn bất thường.
  suspectedOverlap('SUSPECTED_OVERLAP'),

  /// Ứng viên nằm sát vị trí lỗ đạn CŨ từ loạt trước — cần soi zoom kiểm tra
  /// xem là rách cũ hay đạn bắn trúng đè vào lỗ cũ.
  nearPreviousHole('NEAR_PREVIOUS_HOLE');

  const HoleFlag(this.dbValue);

  final String dbValue;

  static HoleFlag? tryFromDbValue(String value) {
    for (final flag in HoleFlag.values) {
      if (flag.dbValue == value) return flag;
    }
    return null;
  }
}

/// Trạng thái xác nhận của một lượt bắn.
enum RoundStatus {
  /// Kết quả tự động / đang chỉnh sửa, CHƯA phải điểm chính thức.
  draft('DRAFT'),

  /// Người chấm đã kiểm duyệt và chốt điểm.
  verified('VERIFIED');

  const RoundStatus(this.dbValue);

  final String dbValue;

  static RoundStatus fromDbValue(String value) =>
      RoundStatus.values.firstWhere((e) => e.dbValue == value,
          orElse: () => RoundStatus.draft);
}

/// Đơn vị bước chỉnh của thước ngắm / ống ngắm.
enum ClickUnit {
  mil('MIL', 'MIL/click'),
  moa('MOA', 'MOA/click'),
  cmPer100m('CM_100M', 'cm/100m/click');

  const ClickUnit(this.dbValue, this.labelVi);

  final String dbValue;
  final String labelVi;

  static ClickUnit fromDbValue(String value) =>
      ClickUnit.values.firstWhere((e) => e.dbValue == value,
          orElse: () => ClickUnit.mil);
}

/// Tình trạng đối chiếu số lỗ phát hiện với số viên khai báo.
enum ShotCountStatus {
  /// Khớp số viên khai báo.
  match,

  /// Thiếu lỗ: nghi trượt bia hoặc chồng lỗ.
  missing,

  /// Dư lỗ: nghi bóng đổ, rách cũ hoặc vật thể lạ.
  extra,
}

/// Hướng lệch ngang của điểm chạm trung bình so với tâm.
enum HorizontalDirection { left, right, centered }

/// Hướng lệch dọc của điểm chạm trung bình so với tâm.
enum VerticalDirection { high, low, centered }
