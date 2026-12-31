import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/templates/target_template_json.dart';
import '../../../domain/entities/caliber_preset.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/entities/military_catalog.dart';
import '../../../domain/entities/target_template.dart';
import '../../providers/providers.dart';

/// Màn hình tạo buổi bắn mới — thiết kế tối giản, chuyên dụng thao trường:
///  1. Chọn loại súng (`STV-380`, `K54`, `TUL-1`).
///  2. Chọn bài bắn tương ứng (Bài 0, 1, 2, 3 tuỳ biến cho STV-380/K54; Bài 1 cho TUL-1).
///  3. Quy tắc mặc định: 3 viên/bia, 10 loạt/tấm bia, lỗ mới ĐỎ / lỗ cũ VÀNG.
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
          targetCode:
              countSame == 0 ? opt.targetCode : '${opt.targetCode}_${countSame + 1}',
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
        const SnackBar(content: Text('Cần chọn ít nhất 1 mục tiêu cho bài bắn.')),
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
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Tạo buổi bắn mới')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            // 1. Chọn loại súng.
            Text(
              '1. Chọn loại súng',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final w in WeaponType.values)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: w == WeaponType.values.last ? 0 : 8,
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

            const SizedBox(height: 20),

            // 2. Chọn bài bắn tương ứng loại súng.
            Text(
              '2. Chọn bài bắn (${_weapon.displayName})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            for (final c in courses)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _CourseCard(
                  key: ValueKey('course_${c.code}'),
                  course: c,
                  selected: _course.code == c.code,
                  onTap: () => _selectCourse(c),
                ),
              ),

            // Bộ chọn bia linh hoạt khi chọn Bài 3.
            if (_course.isCustomizable) ...[
              const SizedBox(height: 8),
              Card(
                color: cs.surfaceContainerHigh,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cấu hình mục tiêu cho Bài 3 (${_customSlots.length} bia)',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Chạm nút chế độ để đổi giữa Tính điểm 5–10 và Tính chạm:',
                        style: TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 8),
                      for (var i = 0; i < _customSlots.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 13,
                                child: Text(
                                  '${i + 1}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _customSlots[i].displayName,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600),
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
                      const Divider(height: 16),
                      const Text(
                        'Thêm nhanh bia vào Bài 3:',
                        style: TextStyle(fontSize: 12),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final opt in MilitaryCourseCatalog.customizableTargets)
                            ActionChip(
                              avatar: const Icon(Icons.add, size: 16),
                              label: Text(opt.displayName,
                                  style: const TextStyle(fontSize: 12)),
                              onPressed: () => _addCustomTarget(opt),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],

            const SizedBox(height: 12),

            // Tóm tắt danh sách bia & quy tắc thao trường.
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.primaryContainer.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: cs.primary.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.verified_user, size: 18, color: cs.primary),
                      const SizedBox(width: 6),
                      Text(
                        'Quy tắc áp dụng (${slots.length} bia × ${RangeRules.shotsPerTarget} viên)',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final s in slots)
                        Chip(
                          visualDensity: VisualDensity.compact,
                          label: Text(
                            '${s.displayName} (${s.scoringMode == TargetScoringMode.ring5To10 ? '5–10đ' : 'Chạm'})',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '• Mỗi bia bắn 3 viên/loạt • Chu kỳ 10 loạt/tấm bia (lưu riêng ≥ 10 ảnh).\n'
                    '• Tự động lấy ảnh loạt trước làm nền cho loạt sau để triệt tiêu lỗ cũ.\n'
                    '• Hiển thị: Lỗ MỚI bôi ĐỎ — Lỗ CŨ bôi VÀNG (có chú thích).',
                    style: TextStyle(fontSize: 12.5, height: 1.35),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Tên buổi bắn (tự sinh, cho phép sửa nhanh).
            TextFormField(
              key: const ValueKey('input_session_name'),
              controller: _nameCtrl,
              onChanged: (_) => _userEditedName = true,
              decoration: const InputDecoration(
                labelText: 'Tên buổi bắn',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Nhập tên buổi bắn' : null,
            ),

            const SizedBox(height: 8),

            // Tuỳ chọn nâng cao (thu gọn để giữ UI đơn giản, gọn gàng).
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text(
                'Tuỳ chọn nâng cao (cự ly, thời tiết, thước ngắm)',
                style: TextStyle(fontSize: 14),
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
                    border: OutlineInputBorder(),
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
                    border: OutlineInputBorder(),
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
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final u in ClickUnit.values)
                                DropdownMenuItem(
                                    value: u, child: Text(u.labelVi)),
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
                                decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Giá trị',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 18),
            FilledButton.icon(
              key: const ValueKey('btn_create_session'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              onPressed: _saving ? null : _submit,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.play_arrow),
              label: const Text('Bắt đầu buổi bắn'),
            ),
          ],
        ),
      ),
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

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        decoration: BoxDecoration(
          color: selected
              ? cs.primaryContainer
              : cs.surfaceContainerHighest.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? cs.primary : Colors.transparent,
            width: 2,
          ),
        ),
        child: Column(
          children: [
            Icon(
              weapon == WeaponType.k54
                  ? Icons.my_location
                  : weapon == WeaponType.tul1
                      ? Icons.bolt
                      : Icons.gps_fixed,
              color: selected ? cs.primary : cs.onSurfaceVariant,
            ),
            const SizedBox(height: 6),
            Text(
              weapon.displayName,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: selected ? cs.onPrimaryContainer : cs.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              weapon.caliberName,
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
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
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? cs.secondaryContainer
              : cs.surfaceContainerHigh.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? cs.primary : cs.outlineVariant.withValues(alpha: 0.4),
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? cs.primary : cs.onSurfaceVariant,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    course.summary,
                    style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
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
