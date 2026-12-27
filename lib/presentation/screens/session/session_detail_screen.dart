import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/export/report_export_service.dart';
import '../../../data/storage/image_storage_service.dart';
import '../../../data/templates/target_template_json.dart';
import '../../../domain/ballistics/sight_adjustment.dart';
import '../../../domain/entities/session_models.dart';
import '../../../domain/entities/target_template.dart';
import '../../providers/providers.dart';
import '../../utils/vi_formatters.dart';

/// Chi tiết buổi bắn: xem lịch sử các lượt bắn, chọn xạ thủ bắt đầu lượt mới,
/// xem lại ảnh trước/sau/đã đánh dấu, và xuất báo cáo CSV / PDF qua share sheet.
class SessionDetailScreen extends ConsumerStatefulWidget {
  const SessionDetailScreen({super.key, required this.sessionId});

  final int sessionId;

  @override
  ConsumerState<SessionDetailScreen> createState() =>
      _SessionDetailScreenState();
}

class _SessionDetailScreenState extends ConsumerState<SessionDetailScreen> {
  ShootingSession? _session;
  TargetTemplate? _template;
  bool _loading = true;
  bool _exporting = false;
  int? _selectedShooterId;

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  Future<void> _loadSession() async {
    final s = await ref
        .read(sessionRepositoryProvider)
        .getById(widget.sessionId);
    if (!mounted) return;
    setState(() {
      _session = s;
      _template =
          s == null ? null : TargetTemplateJson.parse(s.templateJson);
      _loading = false;
    });
  }

  Future<void> _startNewRound() async {
    final s = _session;
    if (s == null) return;
    final roundId = await ref.read(roundRepositoryProvider).createDraft(
          sessionId: s.id,
          declaredShots: s.shotsPerRound,
          shooterId: _selectedShooterId,
        );
    if (!mounted) return;
    context.push('/session/${s.id}/capture/$roundId');
  }

  Future<List<ExportableRound>> _buildExportable(
    List<ShotRound> rounds,
    List<Shooter> shooters,
  ) async {
    final s = _session!;
    final t = _template!;
    final analyzer = ref.read(roundAnalyzerProvider);
    final byId = {for (final sh in shooters) sh.id: sh};
    final clickSpec = (s.clickUnit != null && s.clickValue != null)
        ? SightClickSpec(unit: s.clickUnit!, valuePerClick: s.clickValue!)
        : null;

    final out = <ExportableRound>[];
    for (final r in rounds) {
      final analysis = analyzer.analyze(
        template: t,
        holes: r.holes,
        caliberMm: s.caliberMm,
        rule: s.rule,
        distanceM: s.distanceM,
        declaredShots: r.declaredShots,
        clickSpec: clickSpec,
      );
      Uint8List? markedBytes;
      final imgPath = r.markedImagePath ?? r.rectifiedImagePath;
      if (imgPath != null) {
        final f = ImageStorageService.bestDisplayFile(imgPath);
        if (f.existsSync()) {
          markedBytes = await f.readAsBytes();
        }
      }
      out.add(
        ExportableRound(
          round: r,
          analysis: analysis,
          shooter: r.shooterId == null ? null : byId[r.shooterId],
          markedImageBytes: markedBytes,
        ),
      );
    }
    return out;
  }

  Future<void> _export(String format) async {
    final s = _session;
    if (s == null) return;
    final rounds = ref.read(sessionRoundsProvider(s.id)).value ?? const [];
    final shooters = ref.read(shootersProvider).value ?? const [];
    if (rounds.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chưa có lượt bắn nào để xuất báo cáo.')),
      );
      return;
    }

    setState(() => _exporting = true);
    try {
      final exportSvc = ref.read(reportExportProvider);
      final data = await _buildExportable(rounds, shooters);
      final File file;
      if (format == 'csv') {
        file = await exportSvc.exportCsvFile(session: s, rounds: data);
      } else {
        file = await exportSvc.exportPdfFile(session: s, rounds: data);
      }
      await exportSvc.shareFile(
        file,
        subject: 'Báo cáo TargetScore VN — ${s.name}',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi xuất báo cáo: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _deleteSession() async {
    final s = _session;
    if (s == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xoá buổi bắn?'),
        content: Text(
          'Toàn bộ lượt bắn và ảnh lưu cục bộ của "${s.name}" sẽ bị xoá vĩnh viễn.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xoá'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final rounds = ref.read(sessionRoundsProvider(s.id)).value ?? const [];
    final storage = ref.read(imageStorageProvider);
    for (final r in rounds) {
      await storage.deleteRoundMedia(r.id);
    }
    await ref.read(sessionRepositoryProvider).delete(s.id);
    if (mounted) context.go('/');
  }

  void _openImageGallery(ShotRound r) {
    final items = <(String, String)>[
      if (r.markedImagePath != null) ('Ảnh đã đánh dấu', r.markedImagePath!),
      if (r.rectifiedImagePath != null)
        ('Ảnh đã nắn phẳng', r.rectifiedImagePath!),
      if (r.baselineImagePath != null)
        ('Ảnh TRƯỚC khi bắn', r.baselineImagePath!),
      if (r.afterImagePath != null) ('Ảnh SAU khi bắn', r.afterImagePath!),
    ];
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lượt này chưa có ảnh lưu cục bộ.')),
      );
      return;
    }
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        child: DefaultTabController(
          length: items.length,
          child: SizedBox(
            width: double.maxFinite,
            height: 460,
            child: Column(
              children: [
                TabBar(
                  isScrollable: true,
                  tabs: [for (final it in items) Tab(text: it.$1)],
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      for (final it in items)
                        InteractiveViewer(
                          minScale: 0.8,
                          maxScale: 5,
                          child: Image.file(
                            ImageStorageService.bestDisplayFile(it.$2),
                            cacheWidth: 1280,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Center(
                              child: Text('Không tìm thấy file ảnh trên máy.'),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Đóng'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final s = _session;
    final t = _template;
    if (s == null || t == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Buổi bắn')),
        body: const Center(child: Text('Không tìm thấy buổi bắn.')),
      );
    }

    final roundsAsync = ref.watch(sessionRoundsProvider(s.id));
    final shooters = ref.watch(shootersProvider).value ?? const [];
    final shooterMap = {for (final sh in shooters) sh.id: sh};

    return Scaffold(
      appBar: AppBar(
        title: Text(s.name),
        actions: [
          if (_exporting)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            PopupMenuButton<String>(
              tooltip: 'Xuất báo cáo / Khác',
              onSelected: (v) {
                if (v == 'csv' || v == 'pdf') _export(v);
                if (v == 'delete') _deleteSession();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'pdf',
                  child: ListTile(
                    leading: Icon(Icons.picture_as_pdf),
                    title: Text('Xuất báo cáo PDF'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                PopupMenuItem(
                  value: 'csv',
                  child: ListTile(
                    leading: Icon(Icons.table_chart),
                    title: Text('Xuất bảng điểm CSV'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                PopupMenuDivider(),
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    leading: Icon(Icons.delete_outline, color: Colors.redAccent),
                    title: Text('Xoá buổi bắn'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          // Tóm tắt cấu hình buổi bắn + chọn xạ thủ cho lượt tiếp theo.
          Card(
            margin: const EdgeInsets.all(12),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${t.name} • ${s.distanceM.toStringAsFixed(0)} m • '
                    '${s.caliberName} • ${s.shotsPerRound} viên/lượt',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Luật: ${s.rule.labelVi}'
                    '${s.weatherNote != null ? ' • Thời tiết: ${s.weatherNote}' : ''}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int?>(
                          initialValue: _selectedShooterId,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Xạ thủ cho lượt tiếp theo',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            const DropdownMenuItem<int?>(
                              value: null,
                              child: Text('Không gán xạ thủ'),
                            ),
                            for (final sh in shooters)
                              DropdownMenuItem<int?>(
                                value: sh.id,
                                child: Text('${sh.fullName} (${sh.code})'),
                              ),
                          ],
                          onChanged: (v) =>
                              setState(() => _selectedShooterId = v),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.outlined(
                        tooltip: 'Quản lý xạ thủ',
                        icon: const Icon(Icons.person_add),
                        onPressed: () => context.push('/shooters'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: roundsAsync.when(
              data: (rounds) {
                if (rounds.isEmpty) {
                  return const Center(
                    child: Text(
                      'Chưa có lượt bắn nào.\nNhấn "Chụp lượt mới" để bắt đầu.',
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 88),
                  itemCount: rounds.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final r = rounds[index];
                    final shooter =
                        r.shooterId == null ? null : shooterMap[r.shooterId];
                    final analysis = ref.read(roundAnalyzerProvider).analyze(
                          template: t,
                          holes: r.holes,
                          caliberMm: s.caliberMm,
                          rule: s.rule,
                          distanceM: s.distanceM,
                          declaredShots: r.declaredShots,
                        );
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: r.isVerified
                              ? Colors.green.shade800
                              : Colors.orange.shade800,
                          child: Text('#${r.roundNumber}'),
                        ),
                        title: Text(
                          '${r.isVerified ? 'Đã chốt' : 'Nháp'} — '
                          '${analysis.totalScore}/${analysis.maxPossibleScore} điểm'
                          '${shooter != null ? ' • ${shooter.fullName}' : ''}',
                        ),
                        subtitle: Text(
                          '${r.holes.length}/${r.declaredShots} lỗ'
                          '${analysis.mpiOffset != null ? ' • ${ViFormatters.describeImpactOffset(analysis.mpiOffset!)}' : ''}'
                          '${analysis.extremeSpreadMoa != null ? ' • ${analysis.extremeSpreadMoa!.toStringAsFixed(2)} MOA' : ''}',
                        ),
                        onTap: () {
                          if (r.rectifiedImagePath == null) {
                            context.push('/session/${s.id}/capture/${r.id}');
                          } else {
                            context.push('/round/${r.id}/review');
                          }
                        },
                        trailing: PopupMenuButton<String>(
                          onSelected: (act) async {
                            if (act == 'review') {
                              context.push('/round/${r.id}/review');
                            } else if (act == 'images') {
                              _openImageGallery(r);
                            } else if (act == 'delete') {
                              await ref
                                  .read(imageStorageProvider)
                                  .deleteRoundMedia(r.id);
                              await ref
                                  .read(roundRepositoryProvider)
                                  .delete(r.id);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'review',
                              child: Text('Mở duyệt / hiệu chỉnh'),
                            ),
                            PopupMenuItem(
                              value: 'images',
                              child: Text('Xem ảnh trước / sau / đánh dấu'),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Xoá lượt bắn'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Lỗi tải lượt bắn: $e')),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const ValueKey('fab_new_round'),
        onPressed: _startNewRound,
        icon: const Icon(Icons.camera_alt),
        label: const Text('Chụp lượt mới'),
      ),
    );
  }
}
