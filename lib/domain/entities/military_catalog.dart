import 'dart:convert';

import 'enums.dart';

/// Quy chuẩn số viên mặc định trên mỗi bia trong 1 loạt và chu kỳ thay bia.
class RangeRules {
  const RangeRules._();

  /// Mỗi bia bắn 3 viên trong 1 loạt.
  static const int shotsPerTarget = 3;

  /// Mỗi tấm bia giấy bắn đủ 10 loạt thì thay bia mới.
  static const int maxSeriesPerSheet = 10;
}

/// Danh mục cấp bậc quân hàm phổ biến để chọn nhanh khi nhập xạ thủ.
class MilitaryRanks {
  const MilitaryRanks._();

  static const List<String> presets = [
    'Binh nhì',
    'Binh nhất',
    'Hạ sĩ',
    'Trung sĩ',
    'Thượng sĩ',
    'Thiếu uý',
    'Trung uý',
    'Thượng uý',
    'Đại uý',
    'Thiếu tá',
    'Trung tá',
  ];
}

/// Các loại súng hỗ trợ trên thao trường.
enum WeaponType {
  stv380(
    code: 'STV380',
    displayName: 'STV-380',
    subtitle: 'Súng tiểu liên • 7.62 mm',
    caliberName: '7.62 mm',
    caliberMm: 7.62,
    defaultDistanceM: 100,
  ),
  k54(
    code: 'K54',
    displayName: 'K54',
    subtitle: 'Súng ngắn • Bia 4b, 4c • 7.62 mm',
    caliberName: '7.62 mm',
    caliberMm: 7.62,
    defaultDistanceM: 25,
  ),
  trl(
    code: 'TRL',
    displayName: 'TRL',
    subtitle: 'Súng trung liên • 7.62 mm',
    caliberName: '7.62 mm',
    caliberMm: 7.62,
    defaultDistanceM: 100,
  );

  const WeaponType({
    required this.code,
    required this.displayName,
    required this.subtitle,
    required this.caliberName,
    required this.caliberMm,
    required this.defaultDistanceM,
  });

  final String code;
  final String displayName;
  final String subtitle;
  final String caliberName;
  final double caliberMm;
  final double defaultDistanceM;

  static WeaponType? tryFromCode(String? code) {
    if (code == null) return null;
    final normalized = code.trim().toUpperCase();
    // Tương thích ngược với buổi bắn cũ từng lưu mã TUL1.
    if (normalized == 'TUL1') return WeaponType.trl;
    for (final w in WeaponType.values) {
      if (w.code == normalized) return w;
    }
    return null;
  }
}

/// Chế độ tính điểm cho từng bia trong bài bắn.
enum TargetScoringMode {
  /// Tính điểm vòng từ 5 đến 10 (ngoài vòng 5 = 0 điểm; dùng cho Bia 4 / 4b / 4c).
  ring5To10('RING_5_10', 'Tính điểm 5–10'),

  /// Tính điểm chạm: Trúng (1) / Trượt (0).
  hitMiss('HIT_MISS', 'Tính điểm chạm');

  const TargetScoringMode(this.dbValue, this.labelVi);

  final String dbValue;
  final String labelVi;

  static TargetScoringMode fromDbValue(String? value) {
    for (final m in TargetScoringMode.values) {
      if (m.dbValue == value) return m;
    }
    return TargetScoringMode.ring5To10;
  }
}

/// Một vị trí bia (slot) nằm trong 1 bài bắn.
class CourseTargetSlot {
  const CourseTargetSlot({
    required this.slotIndex,
    required this.targetCode,
    required this.displayName,
    required this.scoringMode,
    required this.templateId,
    this.shotsPerTarget = RangeRules.shotsPerTarget,
  });

  final int slotIndex;

  /// Mã định danh bia (vd `bia_4`, `bia_4b_1`, `bia_7`, `bia_8_1`...).
  final String targetCode;

  /// Tên hiển thị tiếng Việt (vd `Bia số 4`, `Bia số 4b (Lần 1)`).
  final String displayName;
  final TargetScoringMode scoringMode;

  /// Mã mẫu bia JSON mặc định dùng khi chấm điểm bia này.
  final String templateId;
  final int shotsPerTarget;

  Map<String, dynamic> toJson() => {
        'slot_index': slotIndex,
        'target_code': targetCode,
        'display_name': displayName,
        'scoring_mode': scoringMode.dbValue,
        'template_id': templateId,
        'shots_per_target': shotsPerTarget,
      };

  factory CourseTargetSlot.fromJson(Map<String, dynamic> m) => CourseTargetSlot(
        slotIndex: (m['slot_index'] as num).toInt(),
        targetCode: m['target_code'] as String,
        displayName: m['display_name'] as String,
        scoringMode: TargetScoringMode.fromDbValue(m['scoring_mode'] as String?),
        templateId: m['template_id'] as String,
        shotsPerTarget:
            (m['shots_per_target'] as num?)?.toInt() ?? RangeRules.shotsPerTarget,
      );

  static String encodeList(List<CourseTargetSlot> slots) =>
      jsonEncode([for (final s in slots) s.toJson()]);

  static List<CourseTargetSlot> decodeList(String? raw) {
    if (raw == null || raw.trim().isEmpty) return const [];
    try {
      final list = jsonDecode(raw);
      if (list is! List) return const [];
      return [
        for (final item in list)
          if (item is Map<String, dynamic>) CourseTargetSlot.fromJson(item),
      ];
    } catch (_) {
      return const [];
    }
  }
}

/// Định nghĩa một bài bắn gắn với loại súng và mẫu file Word tương ứng.
class ShootingCourse {
  const ShootingCourse({
    required this.code,
    required this.name,
    required this.summary,
    required this.slots,
    required this.wordTemplateAsset,
    required this.wordTemplateLabel,
    this.isCustomizable = false,
  });

  final String code;
  final String name;
  final String summary;
  final List<CourseTargetSlot> slots;

  /// Đường dẫn asset mẫu `.docx` tương ứng để xuất danh sách tổng hợp điểm.
  final String wordTemplateAsset;

  /// Nhãn tên mẫu Word hiển thị cho người dùng biết sẽ xuất ra biểu mẫu nào.
  final String wordTemplateLabel;

  /// `true` cho Bài 3 — cho phép người vận hành tuỳ chọn danh sách bia.
  final bool isCustomizable;

  int get totalShotsPerSeries =>
      slots.fold<int>(0, (sum, s) => sum + s.shotsPerTarget);
}

/// Danh mục các bia chuẩn để người dùng chọn nhanh khi cấu hình Bài 3.
class AvailableTargetOption {
  const AvailableTargetOption({
    required this.targetCode,
    required this.displayName,
    required this.defaultMode,
    required this.defaultTemplateId,
  });

  final String targetCode;
  final String displayName;
  final TargetScoringMode defaultMode;
  final String defaultTemplateId;
}

/// Danh mục bài bắn chuẩn theo từng loại súng (STV-380, K54, TRL) và biểu mẫu
/// Word tổng hợp điểm của Trung đoàn 3 / Tiểu đoàn 9.
class MilitaryCourseCatalog {
  const MilitaryCourseCatalog._();

  static const String templateBia4Id = 'bia_so_4_reference';
  static const String templateHitMissId = 'bia_cham_reference';

  static const String wordStvBai0 = 'assets/word_templates/stv_bai_0.docx';
  static const String wordStvBai1 = 'assets/word_templates/stv_bai_1.docx';
  static const String wordStvBai2 = 'assets/word_templates/stv_bai_2.docx';
  static const String wordStvBai3 = 'assets/word_templates/stv_bai_3.docx';
  static const String wordK54Bai1 = 'assets/word_templates/k54_bai_1.docx';
  static const String wordTrlBai1 = 'assets/word_templates/trl_bai_1.docx';

  static const List<AvailableTargetOption> customizableTargets = [
    AvailableTargetOption(
      targetCode: 'bia_4',
      displayName: 'Bia số 4',
      defaultMode: TargetScoringMode.ring5To10,
      defaultTemplateId: templateBia4Id,
    ),
    AvailableTargetOption(
      targetCode: 'bia_4b',
      displayName: 'Bia số 4b',
      defaultMode: TargetScoringMode.ring5To10,
      defaultTemplateId: templateBia4Id,
    ),
    AvailableTargetOption(
      targetCode: 'bia_4c',
      displayName: 'Bia số 4c',
      defaultMode: TargetScoringMode.ring5To10,
      defaultTemplateId: templateBia4Id,
    ),
    AvailableTargetOption(
      targetCode: 'bia_5',
      displayName: 'Bia số 5',
      defaultMode: TargetScoringMode.hitMiss,
      defaultTemplateId: templateHitMissId,
    ),
    AvailableTargetOption(
      targetCode: 'bia_6b',
      displayName: 'Bia số 6b',
      defaultMode: TargetScoringMode.hitMiss,
      defaultTemplateId: templateHitMissId,
    ),
    AvailableTargetOption(
      targetCode: 'bia_7',
      displayName: 'Bia số 7',
      defaultMode: TargetScoringMode.hitMiss,
      defaultTemplateId: templateHitMissId,
    ),
    AvailableTargetOption(
      targetCode: 'bia_7b',
      displayName: 'Bia số 7b',
      defaultMode: TargetScoringMode.hitMiss,
      defaultTemplateId: templateHitMissId,
    ),
    AvailableTargetOption(
      targetCode: 'bia_7b2',
      displayName: 'Bia số 7b2',
      defaultMode: TargetScoringMode.hitMiss,
      defaultTemplateId: templateHitMissId,
    ),
    AvailableTargetOption(
      targetCode: 'bia_8',
      displayName: 'Bia số 8',
      defaultMode: TargetScoringMode.hitMiss,
      defaultTemplateId: templateHitMissId,
    ),
    AvailableTargetOption(
      targetCode: 'bia_8c',
      displayName: 'Bia số 8c',
      defaultMode: TargetScoringMode.hitMiss,
      defaultTemplateId: templateHitMissId,
    ),
    AvailableTargetOption(
      targetCode: 'bia_10',
      displayName: 'Bia số 10',
      defaultMode: TargetScoringMode.hitMiss,
      defaultTemplateId: templateHitMissId,
    ),
    AvailableTargetOption(
      targetCode: 'bia_16',
      displayName: 'Bia số 16',
      defaultMode: TargetScoringMode.hitMiss,
      defaultTemplateId: templateHitMissId,
    ),
  ];

  static final List<ShootingCourse> _stv380Courses = [
    const ShootingCourse(
      code: 'bai_0',
      name: 'Bài 0 (Bia số 4)',
      summary: '1 bia: Bia số 4 (tính điểm 5–10) • 3 viên/loạt',
      wordTemplateAsset: wordStvBai0,
      wordTemplateLabel: 'STV BIA 4.docx',
      slots: [
        CourseTargetSlot(
          slotIndex: 0,
          targetCode: 'bia_4',
          displayName: 'Bia số 4',
          scoringMode: TargetScoringMode.ring5To10,
          templateId: templateBia4Id,
        ),
      ],
    ),
    const ShootingCourse(
      code: 'bai_1',
      name: 'Bài 1',
      summary: '3 bia: Bia số 4 (5–10đ), Bia số 7 & Bia số 8 • 3 viên/bia',
      wordTemplateAsset: wordStvBai1,
      wordTemplateLabel: 'STV BÀI 1.docx',
      slots: [
        CourseTargetSlot(
          slotIndex: 0,
          targetCode: 'bia_4',
          displayName: 'Bia số 4',
          scoringMode: TargetScoringMode.ring5To10,
          templateId: templateBia4Id,
        ),
        CourseTargetSlot(
          slotIndex: 1,
          targetCode: 'bia_7',
          displayName: 'Bia số 7',
          scoringMode: TargetScoringMode.hitMiss,
          templateId: templateHitMissId,
        ),
        CourseTargetSlot(
          slotIndex: 2,
          targetCode: 'bia_8',
          displayName: 'Bia số 8',
          scoringMode: TargetScoringMode.hitMiss,
          templateId: templateHitMissId,
        ),
      ],
    ),
    const ShootingCourse(
      code: 'bai_2',
      name: 'Bài 2',
      summary: '5 bia tính chạm: Bia 5, 6b, 7b, 10, 8c • 3 viên/bia',
      wordTemplateAsset: wordStvBai2,
      wordTemplateLabel: 'STV BÀI 2.docx',
      slots: [
        CourseTargetSlot(
          slotIndex: 0,
          targetCode: 'bia_5',
          displayName: 'Bia số 5',
          scoringMode: TargetScoringMode.hitMiss,
          templateId: templateHitMissId,
        ),
        CourseTargetSlot(
          slotIndex: 1,
          targetCode: 'bia_6b',
          displayName: 'Bia số 6b',
          scoringMode: TargetScoringMode.hitMiss,
          templateId: templateHitMissId,
        ),
        CourseTargetSlot(
          slotIndex: 2,
          targetCode: 'bia_7b',
          displayName: 'Bia số 7b',
          scoringMode: TargetScoringMode.hitMiss,
          templateId: templateHitMissId,
        ),
        CourseTargetSlot(
          slotIndex: 3,
          targetCode: 'bia_10',
          displayName: 'Bia số 10',
          scoringMode: TargetScoringMode.hitMiss,
          templateId: templateHitMissId,
        ),
        CourseTargetSlot(
          slotIndex: 4,
          targetCode: 'bia_8c',
          displayName: 'Bia số 8c',
          scoringMode: TargetScoringMode.hitMiss,
          templateId: templateHitMissId,
        ),
      ],
    ),
    const ShootingCourse(
      code: 'bai_3',
      name: 'Bài 3',
      summary: '5 bia tính chạm: Bia 5, 6b, 7b, 7b2, 8c (có thể tuỳ biến) • 3 viên/bia',
      wordTemplateAsset: wordStvBai3,
      wordTemplateLabel: 'STV BÀI 3.docx',
      isCustomizable: true,
      slots: [
        CourseTargetSlot(
          slotIndex: 0,
          targetCode: 'bia_5',
          displayName: 'Bia số 5',
          scoringMode: TargetScoringMode.hitMiss,
          templateId: templateHitMissId,
        ),
        CourseTargetSlot(
          slotIndex: 1,
          targetCode: 'bia_6b',
          displayName: 'Bia số 6b',
          scoringMode: TargetScoringMode.hitMiss,
          templateId: templateHitMissId,
        ),
        CourseTargetSlot(
          slotIndex: 2,
          targetCode: 'bia_7b',
          displayName: 'Bia số 7b',
          scoringMode: TargetScoringMode.hitMiss,
          templateId: templateHitMissId,
        ),
        CourseTargetSlot(
          slotIndex: 3,
          targetCode: 'bia_7b2',
          displayName: 'Bia số 7b2',
          scoringMode: TargetScoringMode.hitMiss,
          templateId: templateHitMissId,
        ),
        CourseTargetSlot(
          slotIndex: 4,
          targetCode: 'bia_8c',
          displayName: 'Bia số 8c',
          scoringMode: TargetScoringMode.hitMiss,
          templateId: templateHitMissId,
        ),
      ],
    ),
  ];

  /// Bài bắn riêng cho súng ngắn K54: chỉ bắn Bia 4b và Bia 4c (đúng mẫu K54 bài 1.docx).
  static final List<ShootingCourse> _k54Courses = [
    const ShootingCourse(
      code: 'k54_bai_1',
      name: 'Bài 1 (K54 — Bia 4b, 4c)',
      summary: '4 lượt bia theo bảng điểm: Bia 4b, Bia 4c, Bia 4b, Bia 4c • 3 viên/bia',
      wordTemplateAsset: wordK54Bai1,
      wordTemplateLabel: 'K54 bài 1.docx',
      slots: [
        CourseTargetSlot(
          slotIndex: 0,
          targetCode: 'bia_4b_1',
          displayName: 'Bia 4b (Lần 1)',
          scoringMode: TargetScoringMode.ring5To10,
          templateId: templateBia4Id,
        ),
        CourseTargetSlot(
          slotIndex: 1,
          targetCode: 'bia_4c_1',
          displayName: 'Bia 4c (Lần 1)',
          scoringMode: TargetScoringMode.ring5To10,
          templateId: templateBia4Id,
        ),
        CourseTargetSlot(
          slotIndex: 2,
          targetCode: 'bia_4b_2',
          displayName: 'Bia 4b (Lần 2)',
          scoringMode: TargetScoringMode.ring5To10,
          templateId: templateBia4Id,
        ),
        CourseTargetSlot(
          slotIndex: 3,
          targetCode: 'bia_4c_2',
          displayName: 'Bia 4c (Lần 2)',
          scoringMode: TargetScoringMode.ring5To10,
          templateId: templateBia4Id,
        ),
      ],
    ),
    const ShootingCourse(
      code: 'k54_bia_4b_4c',
      name: 'Bắn cơ bản Bia 4b & 4c',
      summary: '2 bia: Bia số 4b & Bia số 4c (tính điểm 5–10) • 3 viên/bia',
      wordTemplateAsset: wordK54Bai1,
      wordTemplateLabel: 'K54 bài 1.docx',
      slots: [
        CourseTargetSlot(
          slotIndex: 0,
          targetCode: 'bia_4b',
          displayName: 'Bia số 4b',
          scoringMode: TargetScoringMode.ring5To10,
          templateId: templateBia4Id,
        ),
        CourseTargetSlot(
          slotIndex: 1,
          targetCode: 'bia_4c',
          displayName: 'Bia số 4c',
          scoringMode: TargetScoringMode.ring5To10,
          templateId: templateBia4Id,
        ),
      ],
    ),
  ];

  /// Bài bắn cho súng Trung liên (TRL) — khớp bảng điểm trl bài 1.docx (Bia 16, Bia 8, Bia 8).
  static final List<ShootingCourse> _trlCourses = [
    const ShootingCourse(
      code: 'trl_bai_1',
      name: 'Bài 1 (Trung liên — TRL)',
      summary: '3 mục tiêu tính chạm: 1 Bia số 16 & 2 Bia số 8 • 3 viên/bia',
      wordTemplateAsset: wordTrlBai1,
      wordTemplateLabel: 'trl bài 1.docx',
      slots: [
        CourseTargetSlot(
          slotIndex: 0,
          targetCode: 'bia_16',
          displayName: 'Bia số 16',
          scoringMode: TargetScoringMode.hitMiss,
          templateId: templateHitMissId,
        ),
        CourseTargetSlot(
          slotIndex: 1,
          targetCode: 'bia_8_1',
          displayName: 'Bia số 8 (#1)',
          scoringMode: TargetScoringMode.hitMiss,
          templateId: templateHitMissId,
        ),
        CourseTargetSlot(
          slotIndex: 2,
          targetCode: 'bia_8_2',
          displayName: 'Bia số 8 (#2)',
          scoringMode: TargetScoringMode.hitMiss,
          templateId: templateHitMissId,
        ),
      ],
    ),
  ];

  static List<ShootingCourse> coursesFor(WeaponType weapon) {
    switch (weapon) {
      case WeaponType.stv380:
        return _stv380Courses;
      case WeaponType.k54:
        return _k54Courses;
      case WeaponType.trl:
        return _trlCourses;
    }
  }

  static ShootingCourse? findCourse(WeaponType weapon, String? code) {
    if (code == null) return null;
    // Tương thích ngược nếu buổi bắn cũ lưu mã `tul1_bai_1`.
    final normalized = code == 'tul1_bai_1' ? 'trl_bai_1' : code;
    for (final c in coursesFor(weapon)) {
      if (c.code == normalized) return c;
    }
    return null;
  }

  /// Trả về đường dẫn mẫu Word `.docx` tương ứng với `(weapon, courseCode)`.
  static String wordTemplateAssetFor(WeaponType? weapon, String? courseCode) {
    if (weapon != null) {
      final course = findCourse(weapon, courseCode);
      if (course != null) return course.wordTemplateAsset;
      return coursesFor(weapon).first.wordTemplateAsset;
    }
    return wordStvBai0;
  }
}

/// Một lỗ đạn CŨ đã chốt từ các loạt trước trên CÙNG tấm bia giấy.
/// Dùng để:
///  1. Vẽ màu VÀNG (lỗ cũ) phân biệt với lỗ MỚI màu ĐỎ trên cùng 1 ảnh.
///  2. Đối chiếu chống nhận nhầm vết rách cũ thành lỗ đạn mới.
class PreviousHole {
  const PreviousHole({
    required this.id,
    required this.seriesNumber,
    required this.xMm,
    required this.yMm,
    this.source = HoleSource.auto,
  });

  final String id;
  final int seriesNumber;
  final double xMm;
  final double yMm;
  final HoleSource source;
}
