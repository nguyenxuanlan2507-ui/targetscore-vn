import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/templates/target_template_json.dart';
import '../../../domain/entities/caliber_preset.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/entities/military_catalog.dart';
import '../../../domain/entities/target_template.dart';
import '../../providers/providers.dart';
import '../../theme/app_theme.dart';

/// Màn hình tạo buổi bắn mới — chọn trực tiếp loại súng (`STV-380`, `K54`, `TRL`)
/// và bài bắn tương ứng (khớp 1-1 với biểu mẫu Word xuất điểm của Trung đoàn 3):
///  * STV-380: Bài 0 (Bia 4), Bài 1 (Bia 4, 7, 8), Bài 2 (5 bia chạm), Bài 3 (tuỳ biến).
///  * K54: Bài 1 (Bia 4b, 4c, 4b, 4c) hoặc Bắn cơ bản Bia 4b & 4c.
///  * TRL (Trung liên): Bài 1 (1 Bia 16 & 2 Bia 8).
class CreateSessionScreen extends ConsumerStatefulWidget {
  const CreateSessionScreen({super.key});

  @override
  ConsumerState<CreateSessionScreen> createState() =>
      _CreateSessionScreenState();
}

class _CreateSessionScreenState extends ConsumerState<CreateSessionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _distanceCtrl = TextEditingController(text: '100');
  final _weatherCtrl = TextEditingController();
  final _clickValueCtrl = TextEditingController(text: '0.1');

  WeaponType _weapon = WeaponType.stv380;
  late ShootingCourse _course;
  late List<CourseTargetSlot> _customSlots;

  bool _userEditedName = false;
  ScoringRule _rule = ScoringRule.inwardGauging;
  bool _enableSightHelper = false;
  ClickUnit _clickUnit = ClickUnit.mil;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _course = MilitaryCourseCatalog.coursesFor(_weapon).first;
    _customSlots = List<CourseTargetSlot>.from(
      MilitaryCourseCatalog.coursesFor(WeaponType.stv380)
          .firstWhere((c) => c.isCustomizable)
          .slots,
    );
    _distanceCtrl.text = _weapon.defaultDistanceM.toStringAsFixed(0);
    _syncAutoName();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _distanceCtrl.dispose();
    _weatherCtrl.dispose();
    _clickValueCtrl.dispose();
    super.dispose();
  }

  List<CourseTargetSlot> get _activeSlots =>
      _course.isCustomizable ? _customSlots : _course.slots;

  void _syncAutoName() {
    if (_userEditedName) return;
    final now = DateTime.now();
    final date =
        '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}';
    _nameCtrl.text = '${_weapon.displayName} • ${_course.name} • $date';
  }

  void _selectWeapon(WeaponType next) {
    final courses = MilitaryCourseCatalog.coursesFor(next);
    setState(() {
      _weapon = next;
      _course = courses.first;
      _distanceCtrl.text = next.defaultDistanceM.toStringAsFixed(0);
      _syncAutoName();
    });
  }

  void _selectCourse(ShootingCourse next) {
    setState(() {
      _course = next;
      _syncAutoName();
    });
  }

  void _addCustomTarget(AvailableTargetOption opt) {
    setState(() {
      final countSame = _customSlots
          .where((s) => s.targetCode.startsWith(opt.targetCode))
          .length;
      final suffix = countSame == 0 ? '' : ' (#${countSame + 1})';
      _customSlots = [
        ..._customSlots,
        CourseTargetSlot(
          slotIndex: _customSlots.length,
          targetCode: countSame == 0
              ? opt.targetCode
              : '${opt.targetCode}_${countSame + 1}',
          displayName: '${opt.displayName}$suffix',
          scoringMode: opt.defaultMode,
          templateId: opt.defaultTemplateId,
        ),
      ];
    });
  }

  void _toggleCustomSlotMode(int idx) {
    setState(() {
      final cur = _customSlots[idx];
      final nextMode = cur.scoringMode == TargetScoringMode.ring5To10
          ? TargetScoringMode.hitMiss
          : TargetScoringMode.ring5To10;
      _customSlots[idx] = CourseTargetSlot(
        slotIndex: idx,
        targetCode: cur.targetCode,
        displayName: cur.displayName,
        scoringMode: nextMode,
        templateId: nextMode == TargetScoringMode.ring5To10
            ? MilitaryCourseCatalog.templateBia4Id
            : MilitaryCourseCatalog.templateHitMissId,
      );
    });
  }

  void _removeCustomSlot(int idx) {
    if (_customSlots.length <= 1) return;
    setState(() {
      final list = List<CourseTargetSlot>.from(_customSlots)..removeAt(idx);
      _customSlots = [
        for (var i = 0; i < list.length; i++)
          CourseTargetSlot(
            slotIndex: i,
            targetCode: list[i].targetCode,
            displayName: list[i].displayName,
            scoringMode: list[i].scoringMode,
            templateId: list[i].templateId,
            shotsPerTarget: list[i].shotsPerTarget,
          ),
      ];
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final slots = _activeSlots;
    if (slots.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Cần chọn ít nhất 1 mục tiêu cho bài bắn.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final templates = await ref.read(templateRepositoryProvider).loadAll();
      final primarySlot = slots.first;
      TargetTemplate primaryTemplate = templates.firstWhere(
        (t) => t.id == primarySlot.templateId,
        orElse: () => templates.first,
      );

      final distance =
          double.tryParse(_distanceCtrl.text.replaceAll(',', '.')) ??
              _weapon.defaultDistanceM;
      final clickVal = _enableSightHelper
          ? double.tryParse(_clickValueCtrl.text.replaceAll(',', '.'))
          : null;

      final id = await ref.read(sessionRepositoryProvider).create(
            name: _nameCtrl.text.trim(),
            distanceM: distance > 0 ? distance : _weapon.defaultDistanceM,
            template: primaryTemplate,
            templateJson: TargetTemplateJson.encode(primaryTemplate),
            caliber: CaliberPreset(
              id: _weapon.code.toLowerCase(),
              name: _weapon.caliberName,
              diameterMm: _weapon.caliberMm,
            ),
            shotsPerRound: RangeRules.shotsPerTarget,
            rule: _rule,
            weatherNote: _weatherCtrl.text.trim().isEmpty
                ? null
                : _weatherCtrl.text.trim(),
            clickUnit: _enableSightHelper && clickVal != null && clickVal > 0
                ? _clickUnit
                : null,
            clickValue: _enableSightHelper && clickVal != null && clickVal > 0
                ? clickVal
                : null,
            weaponCode: _weapon.code,
            courseCode: _course.code,
            courseSlotsJson: CourseTargetSlot.encodeList(slots),
          );

      if (!mounted) return;
      context.go('/session/$id');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không tạo được buổi bắn: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final courses = MilitaryCourseCatalog.coursesFor(_weapon);
    final slots = _activeSlots;

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            TrungDoanLogo(size: 28, showGoldRing: false),
            SizedBox(width: 10),
            Text('Tạo buổi bắn mới'),
          ],
        ),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
            // Bước 1: Chọn loại súng.
            const _StepHeader(number: '01', title: 'CHỌN LOẠI SÚNG'),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final w in WeaponType.values)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: w == WeaponType.values.last ? 0 : 10,
                      ),
                      child: _WeaponCard(
                        key: ValueKey('weapon_${w.code}'),
                        weapon: w,
                        selected: _weapon == w,
                        onTap: () => _selectWeapon(w),
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 22),

            // Bước 2: Chọn bài bắn tương ứng loại súng.
            _StepHeader(
              number: '02',
              title: 'CHỌN BÀI BẮN (${_weapon.displayName})',
            ),
            const SizedBox(height: 10),
            for (final c in courses)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _CourseCard(
                  key: ValueKey('course_${c.code}'),
                  course: c,
                  selected: _course.code == c.code,
                  onTap: () => _selectCourse(c),
                ),
              ),

            // Bộ chọn bia linh hoạt khi chọn Bài 3.
            if (_course.isCustomizable) ...[
              const SizedBox(height: 4),
              Card(
                color: AppTheme.surfaceElevated,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tuỳ chỉnh mục tiêu Bài 3 (${_customSlots.length} bia)',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.heritageGold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          ActionChip(
                            avatar: const Icon(Icons.looks_3, size: 16),
                            label: const Text(
                              'Mẫu nhanh: 3 bia tính điểm (90đ)',
                              style: TextStyle(fontSize: 11.5),
                            ),
                            onPressed: () {
                              setState(() {
                                _customSlots = const [
                                  CourseTargetSlot(
                                    slotIndex: 0,
                                    targetCode: 'bia_4',
                                    displayName: 'Bia số 4',
                                    scoringMode: TargetScoringMode.ring5To10,
                                    templateId:
                                        MilitaryCourseCatalog.templateBia4Id,
                                  ),
                                  CourseTargetSlot(
                                    slotIndex: 1,
                                    targetCode: 'bia_7',
                                    displayName: 'Bia số 7',
                                    scoringMode: TargetScoringMode.ring5To10,
                                    templateId:
                                        MilitaryCourseCatalog.templateBia4Id,
                                  ),
                                  CourseTargetSlot(
                                    slotIndex: 2,
                                    targetCode: 'bia_8',
                                    displayName: 'Bia số 8',
                                    scoringMode: TargetScoringMode.ring5To10,
                                    templateId:
                                        MilitaryCourseCatalog.templateBia4Id,
                                  ),
                                ];
                              });
                            },
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.looks_5, size: 16),
                            label: const Text(
                              'Mẫu nhanh: 5 bia chạm (STV Bài 3)',
                              style: TextStyle(fontSize: 11.5),
                            ),
                            onPressed: () {
                              setState(() {
                                _customSlots = List<CourseTargetSlot>.from(
                                  MilitaryCourseCatalog.coursesFor(
                                    WeaponType.stv380,
                                  ).firstWhere((c) => c.code == 'bai_3').slots,
                                );
                              });
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Chạm nút chế độ để đổi giữa Tính điểm 5–10 và Tính điểm chạm:',
                        style:
                            TextStyle(fontSize: 12, color: AppTheme.textMuted),
                      ),
                      const SizedBox(height: 10),
                      for (var i = 0; i < _customSlots.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 13,
                                backgroundColor: AppTheme.oliveDeep,
                                foregroundColor: AppTheme.heritageGold,
                                child: Text(
                                  '${i + 1}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _customSlots[i].displayName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              ActionChip(
                                label: Text(
                                  _customSlots[i].scoringMode.labelVi,
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                onPressed: () => _toggleCustomSlotMode(i),
                              ),
                              if (_customSlots.length > 1)
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  icon: const Icon(Icons.close, size: 18),
                                  onPressed: () => _removeCustomSlot(i),
                                ),
                            ],
                          ),
                        ),
                      const Divider(height: 18),
                      const Text(
                        'Thêm nhanh bia vào Bài 3:',
                        style:
                            TextStyle(fontSize: 12, color: AppTheme.textMuted),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final opt
                              in MilitaryCourseCatalog.customizableTargets)
                            ActionChip(
                              avatar: const Icon(Icons.add, size: 16),
                              label: Text(
                                opt.displayName,
                                style: const TextStyle(fontSize: 12),
                              ),
                              onPressed: () => _addCustomTarget(opt),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            // Tóm tắt quy tắc thao trường & mẫu Word xuất điểm.
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppTheme.oliveDeep.withValues(alpha: 0.45),
                    AppTheme.surfaceCard,
                  ],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppTheme.olivePrimary.withValues(alpha: 0.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.verified_user,
                        size: 18,
                        color: AppTheme.heritageGold,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Quy tắc áp dụng (${slots.length} bia × ${RangeRules.shotsPerTarget} viên)',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final s in slots)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: s.scoringMode == TargetScoringMode.ring5To10
                                ? AppTheme.heritageGoldSoft
                                : AppTheme.surfaceElevated,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: s.scoringMode == TargetScoringMode.ring5To10
                                  ? AppTheme.heritageGold.withValues(alpha: 0.6)
                                  : AppTheme.borderSubtle,
                            ),
                          ),
                          child: Text(
                            '${s.displayName} (${s.scoringMode == TargetScoringMode.ring5To10 ? '5–10đ' : 'Chạm'})',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.description,
                        size: 15,
                        color: AppTheme.skyAccent,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Mẫu Word xuất điểm tự động: ${_course.wordTemplateLabel}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.skyAccent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '• Mỗi bia bắn 3 viên/loạt • Chu kỳ 10 loạt/tấm bia (lưu riêng ≥ 10 ảnh).\n'
                    '• Lỗ đạn MỚI bôi ĐỎ — Lỗ đạn CŨ bôi VÀNG (tự động trừ nền liên tiếp).',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // Bước 3: Tên buổi bắn & tuỳ chọn nâng cao.
            const _StepHeader(number: '03', title: 'THÔNG TIN BUỔI BẮN'),
            const SizedBox(height: 10),
            TextFormField(
              key: const ValueKey('input_session_name'),
              controller: _nameCtrl,
              onChanged: (_) => _userEditedName = true,
              decoration: const InputDecoration(
                labelText: 'Tên buổi bắn',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Nhập tên buổi bắn' : null,
            ),

            const SizedBox(height: 8),

            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text(
                'Tuỳ chọn nâng cao (cự ly, thời tiết, thước ngắm)',
                style: TextStyle(fontSize: 13.5, color: AppTheme.textMuted),
              ),
              children: [
                const SizedBox(height: 6),
                TextFormField(
                  key: const ValueKey('input_distance'),
                  controller: _distanceCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Cự ly bắn (m)',
                  ),
                  validator: (v) {
                    final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                    return (n == null || n <= 0) ? 'Cự ly phải > 0' : null;
                  },
                ),
                const SizedBox(height: 10),
                SegmentedButton<ScoringRule>(
                  segments: const [
                    ButtonSegment(
                      value: ScoringRule.inwardGauging,
                      label: Text('Tính liếm vạch'),
                    ),
                    ButtonSegment(
                      value: ScoringRule.centerOnly,
                      label: Text('Chỉ tâm lỗ'),
                    ),
                  ],
                  selected: {_rule},
                  onSelectionChanged: (s) => setState(() => _rule = s.first),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _weatherCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Điều kiện thời tiết (tuỳ chọn)',
                    hintText: 'VD: Nắng nhẹ, gió ngang',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Gợi ý chỉnh thước ngắm (tham khảo)'),
                  value: _enableSightHelper,
                  onChanged: (v) => setState(() => _enableSightHelper = v),
                ),
                if (_enableSightHelper)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<ClickUnit>(
                            initialValue: _clickUnit,
                            decoration: const InputDecoration(
                              labelText: 'Đơn vị bước chỉnh',
                            ),
                            items: [
                              for (final u in ClickUnit.values)
                                DropdownMenuItem(
                                  value: u,
                                  child: Text(u.labelVi),
                                ),
                            ],
                            onChanged: (u) {
                              if (u == null) return;
                              setState(() {
                                _clickUnit = u;
                                if (u == ClickUnit.mil) {
                                  _clickValueCtrl.text = '0.1';
                                } else if (u == ClickUnit.moa) {
                                  _clickValueCtrl.text = '0.25';
                                } else {
                                  _clickValueCtrl.text = '1.0';
                                }
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        SizedBox(
                          width: 110,
                          child: TextFormField(
                            controller: _clickValueCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Giá trị',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 20),
            FilledButton.icon(
              key: const ValueKey('btn_create_session'),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.heritageGold,
                foregroundColor: const Color(0xFF1F1600),
                padding: const EdgeInsets.symmetric(vertical: 15),
              ),
              onPressed: _saving ? null : _submit,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.play_arrow_rounded),
              label: const Text(
                'Bắt đầu buổi bắn',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}

class _StepHeader extends StatelessWidget {
  const _StepHeader({required this.number, required this.title});

  final String number;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
          decoration: BoxDecoration(
            color: AppTheme.heritageGoldSoft,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: AppTheme.heritageGold.withValues(alpha: 0.7),
            ),
          ),
          child: Text(
            number,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              color: AppTheme.heritageGold,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.7,
            color: AppTheme.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _WeaponCard extends StatelessWidget {
  const _WeaponCard({
    super.key,
    required this.weapon,
    required this.selected,
    required this.onTap,
  });

  final WeaponType weapon;
  final bool selected;
  final VoidCallback onTap;

  String get _shortRole {
    switch (weapon) {
      case WeaponType.stv380:
        return 'Tiểu liên';
      case WeaponType.k54:
        return 'Súng ngắn';
      case WeaponType.trl:
        return 'Trung liên';
    }
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
        decoration: BoxDecoration(
          color: selected ? AppTheme.oliveDeep : AppTheme.surfaceCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppTheme.heritageGold : AppTheme.borderSubtle,
            width: selected ? 2 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: AppTheme.heritageGold.withValues(alpha: 0.2),
                    blurRadius: 10,
                  ),
                ]
              : null,
        ),
        child: Column(
          children: [
            Icon(
              weapon == WeaponType.k54
                  ? Icons.my_location
                  : weapon == WeaponType.trl
                      ? Icons.bolt
                      : Icons.gps_fixed,
              color: selected ? AppTheme.heritageGold : AppTheme.textMuted,
              size: 24,
            ),
            const SizedBox(height: 6),
            Text(
              weapon.displayName,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15.5,
                color: selected ? AppTheme.heritageGold : AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              _shortRole,
              style: const TextStyle(fontSize: 11, color: AppTheme.textMuted),
            ),
            const SizedBox(height: 2),
            Text(
              '${weapon.defaultDistanceM.toStringAsFixed(0)} m',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: selected
                    ? const Color(0xFFD7F5D4)
                    : AppTheme.textMuted.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({
    super.key,
    required this.course,
    required this.selected,
    required this.onTap,
  });

  final ShootingCourse course;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: selected ? AppTheme.surfaceElevated : AppTheme.surfaceCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? AppTheme.heritageGold : AppTheme.borderSubtle,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                selected ? Icons.check_circle : Icons.radio_button_unchecked,
                color: selected ? AppTheme.heritageGold : AppTheme.textMuted,
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          course.name,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: selected
                                ? AppTheme.heritageGold
                                : AppTheme.textPrimary,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.skyAccent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          course.wordTemplateLabel,
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.skyAccent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    course.summary,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
