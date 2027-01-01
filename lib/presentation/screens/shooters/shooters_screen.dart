import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/error/app_failure.dart';
import '../../../domain/entities/military_catalog.dart';
import '../../../domain/entities/session_models.dart';
import '../../providers/providers.dart';
import '../../theme/app_theme.dart';

/// Quản lý danh sách xạ thủ (Họ và tên, Cấp bậc, Đơn vị, Mã) — đồng bộ trực tiếp
/// sang mẫu bảng điểm Word (`.docx`) của Trung đoàn 3.
class ShootersScreen extends ConsumerWidget {
  const ShootersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shootersAsync = ref.watch(shootersProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            TrungDoanLogo(size: 28, showGoldRing: false),
            SizedBox(width: 10),
            Text('Danh sách xạ thủ'),
          ],
        ),
      ),
      body: shootersAsync.when(
        data: (items) {
          if (items.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const TrungDoanLogo(size: 68),
                    const SizedBox(height: 16),
                    const Text(
                      'Chưa có xạ thủ nào.\nNhập Họ và tên, Cấp bậc, Đơn vị để tự động điền khi xuất bảng điểm Word.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppTheme.textMuted, height: 1.4),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => _showEditor(context, ref),
                      icon: const Icon(Icons.person_add),
                      label: const Text('Thêm xạ thủ đầu tiên'),
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 88),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final s = items[index];
              final hasRank = s.rank != null && s.rank!.trim().isNotEmpty;
              final hasUnit = s.unit != null && s.unit!.trim().isNotEmpty;
              return Card(
                child: ListTile(
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  leading: CircleAvatar(
                    backgroundColor: AppTheme.oliveDeep,
                    foregroundColor: AppTheme.heritageGold,
                    child: Text(
                      s.fullName.isNotEmpty
                          ? s.fullName.trim()[0].toUpperCase()
                          : '?',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  title: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        s.fullName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      if (hasRank)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.heritageGoldSoft,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: AppTheme.heritageGold.withValues(alpha: 0.6),
                            ),
                          ),
                          child: Text(
                            s.rank!,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.heritageGold,
                            ),
                          ),
                        ),
                    ],
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      [
                        'Mã: ${s.code}',
                        if (hasUnit) 'Đơn vị: ${s.unit}',
                      ].join('  •  '),
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.textMuted,
                      ),
                    ),
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (action) async {
                      if (action == 'edit') {
                        await _showEditor(context, ref, existing: s);
                      } else if (action == 'delete') {
                        await ref.read(shooterRepositoryProvider).delete(s.id);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'edit',
                        child: Text('Sửa thông tin'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Xoá xạ thủ'),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Lỗi tải danh sách xạ thủ: $e')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('fab_add_shooter'),
        onPressed: () => _showEditor(context, ref),
        icon: const Icon(Icons.person_add),
        label: const Text('Thêm xạ thủ'),
      ),
    );
  }

  Future<void> _showEditor(
    BuildContext context,
    WidgetRef ref, {
    Shooter? existing,
  }) async {
    final codeCtrl = TextEditingController(text: existing?.code ?? '');
    final nameCtrl = TextEditingController(text: existing?.fullName ?? '');
    final rankCtrl = TextEditingController(text: existing?.rank ?? '');
    final unitCtrl = TextEditingController(text: existing?.unit ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.military_tech, color: AppTheme.heritageGold),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  existing == null ? 'Thêm xạ thủ mới' : 'Cập nhật xạ thủ',
                  style: const TextStyle(fontSize: 17),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  key: const ValueKey('input_shooter_code'),
                  controller: codeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Mã xạ thủ *',
                    hintText: 'VD: XT01, C9-01',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey('input_shooter_name'),
                  controller: nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Họ và tên *',
                    hintText: 'VD: Nguyễn Văn A',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey('input_shooter_rank'),
                  controller: rankCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Cấp bậc (xuất ra Word)',
                    hintText: 'VD: Binh nhất, Hạ sĩ, Trung uý...',
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final preset in MilitaryRanks.presets.take(8))
                      ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        label: Text(preset, style: const TextStyle(fontSize: 11)),
                        selected: rankCtrl.text.trim() == preset,
                        onSelected: (_) {
                          setModalState(() => rankCtrl.text = preset);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const ValueKey('input_shooter_unit'),
                  controller: unitCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Đơn vị / Đội (xuất ra Word)',
                    hintText: 'VD: Đại đội 9, Tiểu đoàn 9',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Huỷ'),
            ),
            FilledButton(
              key: const ValueKey('btn_save_shooter'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );

    if (saved != true || !context.mounted) return;
    try {
      final repo = ref.read(shooterRepositoryProvider);
      if (existing == null) {
        await repo.add(
          code: codeCtrl.text,
          fullName: nameCtrl.text,
          rank: rankCtrl.text,
          unit: unitCtrl.text,
        );
      } else {
        await repo.update(
          Shooter(
            id: existing.id,
            code: codeCtrl.text.trim(),
            fullName: nameCtrl.text.trim(),
            rank: rankCtrl.text.trim().isEmpty ? null : rankCtrl.text.trim(),
            unit: unitCtrl.text.trim().isEmpty ? null : unitCtrl.text.trim(),
          ),
        );
      }
    } on AppFailure catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }
}
