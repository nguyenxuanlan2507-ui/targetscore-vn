import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/templates/target_template_json.dart';
import '../../../domain/entities/caliber_preset.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/entities/target_template.dart';
import '../../providers/providers.dart';

/// Màn hình tạo buổi bắn mới: tên, cự ly (100–500m), mẫu bia, cỡ đạn,
/// số viên/lượt, luật chấm, thời tiết và thông số click thước ngắm.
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
  final _shotsCtrl = TextEditingController(text: '5');
  final _customCaliberCtrl = TextEditingController(text: '7.62');
  final _weatherCtrl = TextEditingController();
  final _clickValueCtrl = TextEditingController(text: '0.1');

  TargetTemplate? _selectedTemplate;
  CaliberPreset? _selectedCaliber;
  bool _useCustomCaliber = false;
  ScoringRule _rule = ScoringRule.inwardGauging;
  bool _enableSightHelper = true;
  ClickUnit _clickUnit = ClickUnit.mil;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _nameCtrl.text =
        'Huấn luyện ${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _distanceCtrl.dispose();
    _shotsCtrl.dispose();
    _customCaliberCtrl.dispose();
    _weatherCtrl.dispose();
    _clickValueCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final template = _selectedTemplate;
    if (template == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng chọn mẫu bia.')),
      );
      return;
    }

    final CaliberPreset caliber;
    if (_useCustomCaliber) {
      final d = double.tryParse(_customCaliberCtrl.text.replaceAll(',', '.'));
      if (d == null || d <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đường kính đầu đạn phải là số dương.')),
        );
        return;
      }
      caliber = CaliberPreset.custom(d);
    } else {
      if (_selectedCaliber == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Vui lòng chọn cỡ đạn.')),
        );
        return;
      }
      caliber = _selectedCaliber!;
    }

    final distance = double.parse(_distanceCtrl.text.replaceAll(',', '.'));
    final shots = int.parse(_shotsCtrl.text);
    final clickVal = _enableSightHelper
        ? double.tryParse(_clickValueCtrl.text.replaceAll(',', '.'))
        : null;

    setState(() => _saving = true);
    try {
      final id = await ref.read(sessionRepositoryProvider).create(
            name: _nameCtrl.text.trim(),
            distanceM: distance,
            template: template,
            templateJson: TargetTemplateJson.encode(template),
            caliber: caliber,
            shotsPerRound: shots,
            rule: _rule,
            weatherNote:
                _weatherCtrl.text.trim().isEmpty ? null : _weatherCtrl.text.trim(),
            clickUnit: _enableSightHelper && clickVal != null && clickVal > 0
                ? _clickUnit
                : null,
            clickValue: _enableSightHelper && clickVal != null && clickVal > 0
                ? clickVal
                : null,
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
    final templatesAsync = ref.watch(templatesProvider);
    final calibersAsync = ref.watch(caliberPresetsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Tạo buổi bắn mới')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              key: const ValueKey('input_session_name'),
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Tên buổi bắn *',
                border: OutlineInputBorder(),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Nhập tên buổi bắn' : null,
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    key: const ValueKey('input_distance'),
                    controller: _distanceCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Cự ly bắn (m) *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                      return (n == null || n <= 0) ? 'Cự ly > 0' : null;
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    key: const ValueKey('input_shots_per_round'),
                    controller: _shotsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Số viên / lượt *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      return (n == null || n <= 0) ? 'Số nguyên > 0' : null;
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final d in const [100, 200, 300, 500])
                  ActionChip(
                    label: Text('${d}m'),
                    onPressed: () =>
                        setState(() => _distanceCtrl.text = '$d'),
                  ),
                for (final s in const [3, 5, 10])
                  ActionChip(
                    label: Text('$s viên'),
                    onPressed: () => setState(() => _shotsCtrl.text = '$s'),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Mẫu bia', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 6),
            templatesAsync.when(
              data: (items) {
                _selectedTemplate ??= items.isNotEmpty ? items.first : null;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: _selectedTemplate?.id,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final t in items)
                          DropdownMenuItem(
                            value: t.id,
                            child: Text(t.name, overflow: TextOverflow.ellipsis),
                          ),
                      ],
                      onChanged: (id) {
                        setState(() {
                          _selectedTemplate =
                              items.firstWhere((t) => t.id == id);
                        });
                      },
                    ),
                    if (_selectedTemplate?.requiresCalibration == true)
                      Container(
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.amber),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.warning_amber, color: Colors.amber),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _selectedTemplate!.calibrationNote ??
                                    'Mẫu tham khảo - cần hiệu chuẩn số đo thực',
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('Lỗi đọc mẫu bia: $e'),
            ),
            const SizedBox(height: 16),
            Text('Cỡ đạn', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 6),
            calibersAsync.when(
              data: (items) {
                _selectedCaliber ??= items.isNotEmpty ? items.first : null;
                return Column(
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final c in items)
                          ChoiceChip(
                            label: Text(c.name),
                            selected:
                                !_useCustomCaliber && _selectedCaliber?.id == c.id,
                            onSelected: (_) => setState(() {
                              _useCustomCaliber = false;
                              _selectedCaliber = c;
                            }),
                          ),
                        ChoiceChip(
                          label: const Text('Tuỳ chỉnh (mm)'),
                          selected: _useCustomCaliber,
                          onSelected: (_) =>
                              setState(() => _useCustomCaliber = true),
                        ),
                      ],
                    ),
                    if (_useCustomCaliber) ...[
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _customCaliberCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Đường kính đầu đạn (mm)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ],
                );
              },
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text('Lỗi đọc cỡ đạn: $e'),
            ),
            const SizedBox(height: 16),
            Text('Luật chấm điểm',
                style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 6),
            SegmentedButton<ScoringRule>(
              segments: const [
                ButtonSegment(
                  value: ScoringRule.inwardGauging,
                  label: Text('Liếm vạch'),
                ),
                ButtonSegment(
                  value: ScoringRule.centerOnly,
                  label: Text('Chỉ tâm lỗ'),
                ),
              ],
              selected: {_rule},
              onSelectionChanged: (s) => setState(() => _rule = s.first),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _weatherCtrl,
              decoration: const InputDecoration(
                labelText: 'Điều kiện thời tiết (tuỳ chọn)',
                hintText: 'VD: Nắng nhẹ, gió ngang 3 m/s',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Gợi ý chỉnh thước ngắm (tham khảo)'),
              subtitle: const Text(
                'Tính số click ngược hướng MPI — thông số tham khảo huấn luyện.',
              ),
              value: _enableSightHelper,
              onChanged: (v) => setState(() => _enableSightHelper = v),
            ),
            if (_enableSightHelper)
              Row(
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
                          DropdownMenuItem(value: u, child: Text(u.labelVi)),
                      ],
                      onChanged: (u) {
                        if (u == null) return;
                        setState(() {
                          _clickUnit = u;
                          if (u == ClickUnit.mil) _clickValueCtrl.text = '0.1';
                          if (u == ClickUnit.moa) _clickValueCtrl.text = '0.25';
                          if (u == ClickUnit.cmPer100m) {
                            _clickValueCtrl.text = '1.0';
                          }
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 120,
                    child: TextFormField(
                      controller: _clickValueCtrl,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Giá trị/click',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 24),
            FilledButton.icon(
              key: const ValueKey('btn_create_session'),
              onPressed: _saving ? null : _submit,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: const Text('Tạo buổi bắn & Bắt đầu'),
            ),
          ],
        ),
      ),
    );
  }
}
