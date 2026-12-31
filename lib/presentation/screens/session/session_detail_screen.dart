import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/export/report_export_service.dart';
import '../../../data/storage/image_storage_service.dart';
import '../../../data/templates/target_template_json.dart';
import '../../../domain/ballistics/sight_adjustment.dart';
import '../../../domain/entities/military_catalog.dart';
import '../../../domain/entities/session_models.dart';
import '../../../domain/entities/target_template.dart';
import '../../providers/providers.dart';
import '../../utils/vi_formatters.dart';

/// Trạng thái hiện tại của một bia (slot) trên tấm giấy hiện hành (chu kỳ 10 loạt).
class _SlotProgress {
  const _SlotProgress({
    required this.slot,
    required this.currentSheet,
    required this.completedSeries,
    required this.accumulatedOldHoles,
    required this.totalSavedSeriesCount,
    this.latestVerifiedRound,
    this.activeDraftRound,
  });

  final CourseTargetSlot slot;
  final int currentSheet;
  final int completedSeries;
  final int accumulatedOldHoles;
  final int totalSavedSeriesCount;
  final ShotRound? latestVerifiedRound;
  final ShotRound? activeDraftRound;

  bool get needsNewSheet => completedSeries >= RangeRules.maxSeriesPerSheet;
  int get nextSeriesNumber => completedSeries + 1;
}

/// Chi tiết buổi bắn:
///  * Điều phối danh sách bia của bài bắn (1, 3 hoặc 5 bia), mỗi bia theo dõi
///    tiến độ 10 loạt trên cùng 1 tấm giấy & cảnh báo thay bia khi đủ 10/10 loạt.
///  * Tự động nối tiếp ảnh `after.jpg` của Loạt k-1 làm ảnh TRƯỚC cho Loạt k
///    để triệt tiêu lỗ cũ & lưu riêng >= 10 tấm hình cho 10 loạt bắn.
///  * Xem lại ảnh trước/sau/đánh dấu & xuất báo cáo CSV / PDF.
class SessionDetailScreen extends ConsumerStatefulWidget {
  const SessionDetailScreen({super.key, required this.sessionId});

  final int sessionId;

  @override
  ConsumerState<SessionDetailScreen> createState() =>
      _SessionDetailScreenState();
}

class _SessionDetailScreenState extends ConsumerState<SessionDetailScreen> {
  ShootingSession? _session;
  Map<String, TargetTemplate> _templatesById = const {};
  TargetTemplate? _fallbackTemplate;
  bool _loading = true;
  bool _exporting = false;
  int? _selectedShooterId;
  int? _filterSlotIndex; // null = tất cả các bia

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  Future<void> _loadSession() async {
    final s =
        await ref.read(sessionRepositoryProvider).getById(widget.sessionId);
    final allTemplates = await ref.read(templateRepositoryProvider).loadAll();
    if (!mounted) return;
    setState(() {
      _session = s;
      _templatesById = {for (final t in allTemplates) t.id: t};
      _fallbackTemplate =
          s == null ? null : TargetTemplateJson.parse(s.templateJson);
      _loading = false;
    });
  }

  TargetTemplate _templateForRound(ShotRound r) {
    final s = _session!;
    final slot = s.courseSlots.firstWhere(
      (sl) => sl.slotIndex == r.targetSlotIndex,
      orElse: () => s.courseSlots.first,
    );
    return _templatesById[slot.templateId] ?? _fallbackTemplate!;
  }

  _SlotProgress _computeSlotProgress(
    CourseTargetSlot slot,
    List<ShotRound> allRounds,
  ) {
    final slotRounds = allRounds
        .where((r) => r.targetSlotIndex == slot.slotIndex)
        .toList();
    if (slotRounds.isEmpty) {
      return _SlotProgress(
        slot: slot,
        currentSheet: 1,
        completedSeries: 0,
        accumulatedOldHoles: 0,
        totalSavedSeriesCount: 0,
      );
    }
    final maxSheet = slotRounds
        .map((r) => r.targetSheetNumber)
        .reduce((a, b) => a > b ? a : b);
    final sheetRounds = slotRounds
        .where((r) => r.targetSheetNumber == maxSheet)
        .toList()
      ..sort((a, b) => a.seriesNumber.compareTo(b.seriesNumber));

    final verified = sheetRounds.where((r) => r.isVerified).toList();
    final drafts = sheetRounds.where((r) => !r.isVerified).toList();
    final oldHoleCount =
        verified.fold<int>(0, (sum, r) => sum + r.holes.length);

    return _SlotProgress(
      slot: slot,
      currentSheet: maxSheet,
      completedSeries: verified.length,
      accumulatedOldHoles: oldHoleCount,
      totalSavedSeriesCount:
          slotRounds.where((r) => r.afterImagePath != null).length,
      latestVerifiedRound: verified.isEmpty ? null : verified.last,
      activeDraftRound: drafts.isEmpty ? null : drafts.last,
    );
  }

  Future<void> _startCaptureForSlot(
    _SlotProgress prog, {
    bool forceNewSheet = false,
  }) async {
    final s = _session;
    if (s == null) return;

    // Nếu đang có bản nháp dở cho chính bia đó và không đổi bia mới -> mở lại.
    if (!forceNewSheet && prog.activeDraftRound != null) {
      final d = prog.activeDraftRound!;
      if (d.rectifiedImagePath != null) {
        context.push('/round/${d.id}/review');
      } else {
        context.push('/session/${s.id}/capture/${d.id}');
      }
      return;
    }

    final isNewSheet = forceNewSheet || prog.needsNewSheet;
    final nextSheet = isNewSheet ? prog.currentSheet + 1 : prog.currentSheet;
    final nextSeries = isNewSheet ? 1 : prog.nextSeriesNumber;

    // Tự động nối tiếp ảnh `after.jpg` của Loạt k-1 làm ảnh TRƯỚC cho Loạt k!
    final rollingBaselinePath = (!isNewSheet && nextSeries > 1)
        ? prog.latestVerifiedRound?.afterImagePath
        : null;

    final roundId = await ref.read(roundRepositoryProvider).createDraft(
          sessionId: s.id,
          declaredShots: prog.slot.shotsPerTarget,
          shooterId: _selectedShooterId,
          seriesNumber: nextSeries,
          targetSheetNumber: nextSheet,
          targetSlotIndex: prog.slot.slotIndex,
          targetSlotName: prog.slot.displayName,
          scoringMode: prog.slot.scoringMode,
          baselineImagePath: rollingBaselinePath,
        );
    if (!mounted) return;
    context.push('/session/${s.id}/capture/$roundId');
  }

  Future<void> _confirmReplaceSheet(_SlotProgress prog) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Thay bia giấy mới — ${prog.slot.displayName}?'),
        content: Text(
          'Tấm bia #${prog.currentSheet} đã bắn ${prog.completedSeries}/${RangeRules.maxSeriesPerSheet} loạt.\n'
          'Toàn bộ lịch sử ảnh và điểm của tấm bia #${prog.currentSheet} vẫn được lưu giữ; '
          'tấm bia #${prog.currentSheet + 1} sẽ bắt đầu lại từ Loạt 1/10 (chụp ảnh nền bia trống mới).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Huỷ'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('Bắt đầu Tấm #${prog.currentSheet + 1}'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _startCaptureForSlot(prog, forceNewSheet: true);
    }
  }

  Future<List<ExportableRound>> _buildExportable(
    List<ShotRound> rounds,
    List<Shooter> shooters,
  ) async {
    final s = _session!;
    final analyzer = ref.read(roundAnalyzerProvider);
    final byId = {for (final sh in shooters) sh.id: sh};
    final clickSpec = (s.clickUnit != null && s.clickValue != null)
        ? SightClickSpec(unit: s.clickUnit!, valuePerClick: s.clickValue!)
        : null;

    final out = <ExportableRound>[];
    for (final r in rounds) {
      final t = _templateForRound(r);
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
      final File file = format == 'csv'
          ? await exportSvc.exportCsvFile(session: s, rounds: data)
          : await exportSvc.exportPdfFile(session: s, rounds: data);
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
          'Toàn bộ lịch sử loạt bắn và ảnh lưu cục bộ của "${s.name}" sẽ bị xoá vĩnh viễn.',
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
      if (r.markedImagePath != null)
        ('Ảnh đánh dấu (Đỏ/Vàng)', r.markedImagePath!),
      if (r.rectifiedImagePath != null)
        ('Ảnh đã nắn phẳng', r.rectifiedImagePath!),
      if (r.afterImagePath != null) ('Ảnh SAU loạt ${r.seriesNumber}', r.afterImagePath!),
      if (r.baselineImagePath != null)
        ('Ảnh TRƯỚC (Nền)', r.baselineImagePath!),
    ];
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Loạt này chưa có ảnh lưu cục bộ.')),
      );
      return;
    }
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(12),
        child: DefaultTabController(
          length: items.length,
          child: SizedBox(
            width: double.maxFinite,
            height: 520,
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
                          maxScale: 8.0,
                          child: Image.file(
                            ImageStorageService.bestDisplayFile(it.$2),
                            cacheWidth: 1600,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Center(
                              child: Text('Không tìm thấy file ảnh trên máy.'),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Đóng'),
                  ),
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
    if (s == null || _fallbackTemplate == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Buổi bắn')),
        body: const Center(child: Text('Không tìm thấy buổi bắn.')),
      );
    }

    final roundsAsync = ref.watch(sessionRoundsProvider(s.id));
    final shooters = ref.watch(shootersProvider).value ?? const [];
    final shooterMap = {for (final sh in shooters) sh.id: sh};
    final slots = s.courseSlots;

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
                    leading:
                        Icon(Icons.delete_outline, color: Colors.redAccent),
                    title: Text('Xoá buổi bắn'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
        ],
      ),
      body: roundsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Lỗi tải lịch sử loạt bắn: $e')),
        data: (rounds) {
          final slotProgresses = [
            for (final slot in slots) _computeSlotProgress(slot, rounds),
          ];
          final savedPhotosCount =
              rounds.where((r) => r.afterImagePath != null).length;

          final filteredRounds = _filterSlotIndex == null
              ? rounds.reversed.toList()
              : rounds
                  .where((r) => r.targetSlotIndex == _filterSlotIndex)
                  .toList()
                  .reversed
                  .toList();

          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 92),
            children: [
              // Thông tin súng, bài bắn & chọn xạ thủ.
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          if (s.weapon != null)
                            Chip(
                              visualDensity: VisualDensity.compact,
                              avatar: const Icon(Icons.gps_fixed, size: 16),
                              label: Text(s.weapon!.displayName),
                            ),
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              '${slots.length} bia × ${RangeRules.shotsPerTarget} viên',
                            ),
                          ),
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text('Đã lưu $savedPhotosCount ảnh loạt'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Cự ly ${s.distanceM.toStringAsFixed(0)} m • ${s.caliberName} • '
                        'Chu kỳ ${RangeRules.maxSeriesPerSheet} loạt/bia'
                        '${s.weatherNote != null ? ' • ${s.weatherNote}' : ''}',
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
                                labelText: 'Xạ thủ loạt tiếp theo',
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

              const SizedBox(height: 12),

              // Bảng theo dõi từng bia trong chu kỳ 10 loạt.
              Text(
                'Mục tiêu trong bài bắn (Chu kỳ 10 loạt / tấm bia)',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 6),
              for (final prog in slotProgresses)
                _TargetSlotCard(
                  progress: prog,
                  onCapture: () => _startCaptureForSlot(prog),
                  onReplaceSheet: () => _confirmReplaceSheet(prog),
                ),

              const SizedBox(height: 14),

              // Lịch sử ảnh các loạt bắn (lọc theo bia).
              Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Lịch sử các loạt bắn (${rounds.length})',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text(
                    'Đỏ: Mới • Vàng: Cũ',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
              if (slots.length > 1) ...[
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: const Text('Tất cả'),
                        selected: _filterSlotIndex == null,
                        onSelected: (_) =>
                            setState(() => _filterSlotIndex = null),
                      ),
                      const SizedBox(width: 6),
                      for (final sl in slots)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(sl.displayName),
                            selected: _filterSlotIndex == sl.slotIndex,
                            onSelected: (_) => setState(
                                () => _filterSlotIndex = sl.slotIndex),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 8),
              if (filteredRounds.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'Chưa có loạt bắn nào.\nChọn một bia ở trên hoặc bấm nút "Chụp loạt tiếp theo" bên dưới.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              else
                for (final r in filteredRounds)
                  _RoundHistoryTile(
                    round: r,
                    shooter:
                        r.shooterId == null ? null : shooterMap[r.shooterId],
                    analysis: ref.read(roundAnalyzerProvider).analyze(
                          template: _templateForRound(r),
                          holes: r.holes,
                          caliberMm: s.caliberMm,
                          rule: s.rule,
                          distanceM: s.distanceM,
                          declaredShots: r.declaredShots,
                        ),
                    onTap: () {
                      if (r.rectifiedImagePath == null) {
                        context.push('/session/${s.id}/capture/${r.id}');
                      } else {
                        context.push('/round/${r.id}/review');
                      }
                    },
                    onOpenImages: () => _openImageGallery(r),
                    onDelete: () async {
                      await ref
                          .read(imageStorageProvider)
                          .deleteRoundMedia(r.id);
                      await ref.read(roundRepositoryProvider).delete(r.id);
                    },
                  ),
            ],
          );
        },
      ),
      floatingActionButton: roundsAsync.whenOrNull(
        data: (rounds) {
          final slotProgresses = [
            for (final slot in slots) _computeSlotProgress(slot, rounds),
          ];
          final nextProg = slotProgresses.reduce(
            (a, b) => (a.currentSheet * 100 + a.completedSeries) <=
                    (b.currentSheet * 100 + b.completedSeries)
                ? a
                : b,
          );
          final label = nextProg.needsNewSheet
              ? 'Thay bia mới (${nextProg.slot.displayName})'
              : 'Chụp ${nextProg.slot.displayName} • Loạt ${nextProg.nextSeriesNumber}/10';
          return FloatingActionButton.extended(
            key: const ValueKey('fab_new_round'),
            onPressed: () => nextProg.needsNewSheet
                ? _confirmReplaceSheet(nextProg)
                : _startCaptureForSlot(nextProg),
            icon: Icon(
                nextProg.needsNewSheet ? Icons.autorenew : Icons.camera_alt),
            label: Text(label),
          );
        },
      ),
    );
  }
}

class _TargetSlotCard extends StatelessWidget {
  const _TargetSlotCard({
    required this.progress,
    required this.onCapture,
    required this.onReplaceSheet,
  });

  final _SlotProgress progress;
  final VoidCallback onCapture;
  final VoidCallback onReplaceSheet;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final slot = progress.slot;
    final full = progress.needsNewSheet;
    final hasRollingBase = !full &&
        progress.nextSeriesNumber > 1 &&
        progress.latestVerifiedRound?.afterImagePath != null;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: full
            ? const BorderSide(color: Colors.amber, width: 1.5)
            : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${slot.displayName}  •  Tấm #${progress.currentSheet}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: slot.scoringMode == TargetScoringMode.ring5To10
                        ? cs.primaryContainer
                        : cs.tertiaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    slot.scoringMode.labelVi,
                    style: const TextStyle(fontSize: 11.5),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Thanh 10 nấc loạt bắn trên cùng tấm bia giấy.
            Row(
              children: [
                for (var i = 1; i <= RangeRules.maxSeriesPerSheet; i++)
                  Expanded(
                    child: Container(
                      height: 8,
                      margin: EdgeInsets.only(
                        right: i == RangeRules.maxSeriesPerSheet ? 0 : 3,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        color: i <= progress.completedSeries
                            ? Colors.greenAccent.shade400
                            : (i == progress.nextSeriesNumber && !full)
                                ? cs.primary.withValues(alpha: 0.45)
                                : cs.surfaceContainerHighest,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              full
                  ? '⚠ Đã bắn đủ 10/10 loạt — Cần thay tấm bia giấy mới!'
                  : 'Tiến độ: ${progress.completedSeries}/10 loạt • '
                      'Lỗ cũ tích luỹ: ${progress.accumulatedOldHoles} (vàng) • '
                      'Ảnh đã lưu: ${progress.totalSavedSeriesCount}',
              style: TextStyle(
                fontSize: 12,
                color: full ? Colors.amber : cs.onSurfaceVariant,
                fontWeight: full ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            if (hasRollingBase)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  '✓ Tự động lấy ảnh Loạt ${progress.completedSeries} làm ảnh nền — Loạt ${progress.nextSeriesNumber} chỉ cần chụp 1 ảnh.',
                  style: TextStyle(fontSize: 11.5, color: cs.primary),
                ),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: full
                      ? FilledButton.icon(
                          onPressed: onReplaceSheet,
                          icon: const Icon(Icons.autorenew),
                          label: Text(
                              'Thay bia mới (Tấm #${progress.currentSheet + 1})'),
                        )
                      : FilledButton.icon(
                          onPressed: onCapture,
                          icon: const Icon(Icons.camera_alt, size: 18),
                          label: Text(
                            progress.activeDraftRound != null
                                ? 'Tiếp tục Loạt ${progress.activeDraftRound!.seriesNumber}/10 (Nháp)'
                                : 'Chụp Loạt ${progress.nextSeriesNumber}/10',
                          ),
                        ),
                ),
                if (!full && progress.completedSeries > 0) ...[
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: onReplaceSheet,
                    icon: const Icon(Icons.layers_clear, size: 18),
                    label: const Text('Thay bia'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundHistoryTile extends StatelessWidget {
  const _RoundHistoryTile({
    required this.round,
    required this.shooter,
    required this.analysis,
    required this.onTap,
    required this.onOpenImages,
    required this.onDelete,
  });

  final ShotRound round;
  final Shooter? shooter;
  final dynamic analysis;
  final VoidCallback onTap;
  final VoidCallback onOpenImages;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final hits = analysis.shots.where((s) => !s.isMiss).length as int;
    final resultText = round.isHitMissMode
        ? 'Trúng $hits/${round.declaredShots} viên'
        : '${analysis.totalScore}/${analysis.maxPossibleScore} điểm';

    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              round.isVerified ? Colors.green.shade800 : Colors.orange.shade800,
          child: Text(
            'L${round.seriesNumber}',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
        ),
        title: Text(
          '${round.targetSlotName ?? 'Bia chính'} (Tấm #${round.targetSheetNumber}) — $resultText',
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        subtitle: Text(
          '${round.isVerified ? 'Đã chốt' : 'Nháp'} • '
          '${round.holes.length}/${round.declaredShots} lỗ mới'
          '${shooter != null ? ' • ${shooter!.fullName}' : ''}'
          '${analysis.mpiOffset != null ? ' • ${ViFormatters.describeImpactOffset(analysis.mpiOffset!)}' : ''}',
          style: const TextStyle(fontSize: 12),
        ),
        onTap: onTap,
        trailing: PopupMenuButton<String>(
          onSelected: (act) {
            if (act == 'review') onTap();
            if (act == 'images') onOpenImages();
            if (act == 'delete') onDelete();
          },
          itemBuilder: (_) => const [
            PopupMenuItem(
              value: 'review',
              child: Text('Mở duyệt / Soi Zoom'),
            ),
            PopupMenuItem(
              value: 'images',
              child: Text('Xem ảnh lưu (Đỏ/Vàng & Trước/Sau)'),
            ),
            PopupMenuItem(
              value: 'delete',
              child: Text('Xoá loạt này'),
            ),
          ],
        ),
      ),
    );
  }
}
