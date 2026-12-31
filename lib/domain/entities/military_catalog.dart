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

/// Các loại súng hỗ trợ trên thao trường.
enum WeaponType {
  stv380(
    code: 'STV380',
    displayName: 'STV-380',
    subtitle: 'Súng trường tấn công • 7.62 mm',
    caliberName: '7.62 mm',
    caliberMm: 7.62,
    defaultDistanceM: 100,
  ),
  k54(
    code: 'K54',
    displayName: 'K54',
    subtitle: 'Súng ngắn • 7.62 mm',
    caliberName: '7.62 mm',
    caliberMm: 7.62,
    defaultDistanceM: 25,
  ),
  tul1(
    code: 'TUL1',
    displayName: 'TUL-1',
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
    for (final w in WeaponType.values) {
      if (w.code == code) return w;
    }
    return null;
  }
}

/// Chế độ tính điểm cho từng bia trong bài bắn.
enum TargetScoringMode {
  /// Tính điểm vòng từ 5 đến 10 (ngoài vòng 5 = 0 điểm; dùng cho Bia số 4).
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

  /// Mã định danh bia (vd `bia_4`, `bia_7`, `bia_8`, `bia_76_1`...).
  final String targetCode;

  /// Tên hiển thị tiếng Việt (vd `Bia số 4`, `Bia số 76 (#1)`).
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

/// Định nghĩa một bài bắn gắn với loại súng.
class ShootingCourse {
  const ShootingCourse({
    required this.code,
    required this.name,
    required this.summary,
    required this.slots,
    this.isCustomizable = false,
  });

  final String code;
  final String name;
  final String summary;
  final List<CourseTargetSlot> slots;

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

/// Danh mục bài bắn chuẩn theo yêu cầu nghiệp vụ.
class MilitaryCourseCatalog {
  const MilitaryCourseCatalog._();

  static const String templateBia4Id = 'bia_so_4_reference';
  static const String templateHitMissId = 'bia_cham_reference';

  static const List<AvailableTargetOption> customizableTargets = [
    AvailableTargetOption(
      targetCode: 'bia_4',
      displayName: 'Bia số 4',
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
      targetCode: 'bia_6',
      displayName: 'Bia số 6',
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
    AvailableTargetOption(
      targetCode: 'bia_76',
      displayName: 'Bia số 76',
      defaultMode: TargetScoringMode.hitMiss,
      defaultTemplateId: templateHitMissId,
    ),
  ];

  static final List<ShootingCourse> _stvAndK54Courses = [
    const ShootingCourse(
      code: 'bai_0',
      name: 'Bài 0',
      summary: '1 bia: Bia số 4 (tính điểm 5–10) • 3 viên/loạt',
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
      summary: '3 bia: Bia số 4 (5–10đ), Bia số 7 & Bia số 8 (chạm) • 3 viên/bia',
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
      summary: '5 bia tính chạm: Bia 5, 6, 10, 7b, 8c • 3 viên/bia',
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
          targetCode: 'bia_6',
          displayName: 'Bia số 6',
          scoringMode: TargetScoringMode.hitMiss,
          templateId: templateHitMissId,
        ),
        CourseTargetSlot(
          slotIndex: 2,
          targetCode: 'bia_10',
          displayName: 'Bia số 10',
          scoringMode: TargetScoringMode.hitMiss,
          templateId: templateHitMissId,
        ),
        CourseTargetSlot(
          slotIndex: 3,
          targetCode: 'bia_7b',
          displayName: 'Bia số 7b',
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
      name: 'Bài 3 (Tuỳ biến)',
      summary: 'Cấu hình linh hoạt danh sách bia & chế độ chấm • 3 viên/bia',
      isCustomizable: true,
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
  ];

  static final List<ShootingCourse> _tul1Courses = [
    const ShootingCourse(
      code: 'tul1_bai_1',
      name: 'Bài 1 (TUL-1)',
      summary: '3 mục tiêu tính chạm: 1 Bia số 16 & 2 Bia số 76 • 3 viên/bia',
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
          targetCode: 'bia_76_1',
          displayName: 'Bia số 76 (#1)',
          scoringMode: TargetScoringMode.hitMiss,
          templateId: templateHitMissId,
        ),
        CourseTargetSlot(
          slotIndex: 2,
          targetCode: 'bia_76_2',
          displayName: 'Bia số 76 (#2)',
          scoringMode: TargetScoringMode.hitMiss,
          templateId: templateHitMissId,
        ),
      ],
    ),
  ];

  static List<ShootingCourse> coursesFor(WeaponType weapon) {
    switch (weapon) {
      case WeaponType.stv380:
      case WeaponType.k54:
        return _stvAndK54Courses;
      case WeaponType.tul1:
        return _tul1Courses;
    }
  }

  static ShootingCourse? findCourse(WeaponType weapon, String code) {
    for (final c in coursesFor(weapon)) {
      if (c.code == code) return c;
    }
    return null;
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
