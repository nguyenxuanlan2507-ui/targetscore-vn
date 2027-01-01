import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/error/app_failure.dart';
import '../../../data/templates/target_template_json.dart';
import '../../../domain/entities/target_template.dart';
import '../../providers/providers.dart';
import '../../theme/app_theme.dart';

/// Quản lý mẫu bia JSON (xem mẫu dựng sẵn, nhập mẫu tuỳ chỉnh như bia số 4/7).
class TemplatesScreen extends ConsumerWidget {
  const TemplatesScreen({super.key});

  static const _builtInIds = {
    'bia_so_4_reference',
    'bia_cham_reference',
    'concentric_default',
    'polygon_reference',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final templatesAsync = ref.watch(templatesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            TrungDoanLogo(size: 28, showGoldRing: false),
            SizedBox(width: 10),
            Text('Quản lý mẫu bia (JSON)'),
          ],
        ),
      ),
      body: templatesAsync.when(
        data: (items) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final t = items[index];
            final isCustom = !_builtInIds.contains(t.id);
            return Card(
              child: ListTile(
                leading: Icon(
                  t is ConcentricTemplate
                      ? Icons.adjust
                      : Icons.pentagon_outlined,
                  color: t.requiresCalibration ? Colors.amber : null,
                ),
                title: Text(t.name),
                subtitle: Text(
                  '${t.widthMm.toStringAsFixed(0)} × ${t.heightMm.toStringAsFixed(0)} mm'
                  ' • ${t.zones.length} vùng điểm'
                  '${t.aruco.enabled ? ' • ArUco' : ''}'
                  '${t.requiresCalibration ? '\n⚠ ${t.calibrationNote}' : ''}',
                ),
                isThreeLine: t.requiresCalibration,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Xem JSON',
                      icon: const Icon(Icons.code),
                      onPressed: () => _showJsonViewer(context, t),
                    ),
                    if (isCustom)
                      IconButton(
                        tooltip: 'Xoá mẫu tuỳ chỉnh',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          await ref
                              .read(templateRepositoryProvider)
                              .deleteCustom(t.id);
                          ref.invalidate(templatesProvider);
                        },
                      ),
                  ],
                ),
              ),
            );
          },
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Lỗi tải mẫu bia: $e')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showImportDialog(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Nhập mẫu JSON'),
      ),
    );
  }

  void _showJsonViewer(BuildContext context, TargetTemplate template) {
    final json = TargetTemplateJson.encode(template);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(template.name),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              json,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  Future<void> _showImportDialog(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    String? errorMsg;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Nhập mẫu bia từ JSON'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Dán nội dung JSON đã hiệu chuẩn số đo thực (vd: bia số 4, bia số 7). '
                  'Trường "id" phải khác mẫu dựng sẵn.',
                  style: TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: ctrl,
                  maxLines: 10,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                    hintText: '{"schema_version": 1, "id": "bia_so_4_thuc", ...}',
                    errorText: errorMsg,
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
              onPressed: () async {
                try {
                  await ref
                      .read(templateRepositoryProvider)
                      .saveCustomFromJson(ctrl.text);
                  ref.invalidate(templatesProvider);
                  if (ctx.mounted) Navigator.of(ctx).pop(true);
                } on AppFailure catch (e) {
                  setState(() => errorMsg = e.message);
                }
              },
              child: const Text('Kiểm tra & Lưu'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã lưu mẫu bia tuỳ chỉnh.')),
      );
    }
  }
}
