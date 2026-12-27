import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/error/app_failure.dart';
import '../../../domain/entities/session_models.dart';
import '../../providers/providers.dart';

/// Quản lý danh sách xạ thủ (mã, họ tên, đơn vị/đội) hoàn toàn offline.
class ShootersScreen extends ConsumerWidget {
  const ShootersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shootersAsync = ref.watch(shootersProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Danh sách xạ thủ')),
      body: shootersAsync.when(
        data: (items) {
          if (items.isEmpty) {
            return const Center(
              child: Text(
                'Chưa có xạ thủ nào.\nNhấn nút + để thêm xạ thủ mới.',
                textAlign: TextAlign.center,
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 80),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 6),
            itemBuilder: (context, index) {
              final s = items[index];
              return Card(
                child: ListTile(
                  leading: CircleAvatar(
                    child: Text(
                      s.fullName.isNotEmpty
                          ? s.fullName.trim()[0].toUpperCase()
                          : '?',
                    ),
                  ),
                  title: Text('${s.fullName} (${s.code})'),
                  subtitle: s.unit != null ? Text('Đơn vị: ${s.unit}') : null,
                  trailing: PopupMenuButton<String>(
                    onSelected: (action) async {
                      if (action == 'edit') {
                        await _showEditor(context, ref, existing: s);
                      } else if (action == 'delete') {
                        await ref.read(shooterRepositoryProvider).delete(s.id);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Sửa thông tin')),
                      PopupMenuItem(value: 'delete', child: Text('Xoá xạ thủ')),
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
    final unitCtrl = TextEditingController(text: existing?.unit ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Thêm xạ thủ mới' : 'Cập nhật xạ thủ'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const ValueKey('input_shooter_code'),
              controller: codeCtrl,
              decoration: const InputDecoration(labelText: 'Mã xạ thủ *'),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('input_shooter_name'),
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Họ và tên *'),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('input_shooter_unit'),
              controller: unitCtrl,
              decoration: const InputDecoration(labelText: 'Đơn vị / Đội'),
            ),
          ],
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
    );

    if (saved != true || !context.mounted) return;
    try {
      final repo = ref.read(shooterRepositoryProvider);
      if (existing == null) {
        await repo.add(
          code: codeCtrl.text,
          fullName: nameCtrl.text,
          unit: unitCtrl.text,
        );
      } else {
        await repo.update(
          Shooter(
            id: existing.id,
            code: codeCtrl.text.trim(),
            fullName: nameCtrl.text.trim(),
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
