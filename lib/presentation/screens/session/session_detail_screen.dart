import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/export/report_export_service.dart';
import '../../../data/export/word_export_service.dart';
import '../../../data/storage/image_storage_service.dart';
import '../../../data/templates/target_template_json.dart';
import '../../../domain/ballistics/sight_adjustment.dart';
import '../../../domain/entities/military_catalog.dart';
import '../../../domain/entities/session_models.dart';
import '../../../domain/entities/target_template.dart';
import '../../../domain/scoring/score_evaluator.dart';
import '../../providers/providers.dart';
import '../../theme/app_theme.dart';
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
///  * Điều phối danh sách bia của bài bắn, theo dõi chu kỳ 10 loạt / tấm bia.
///  * Tự động nối tiếp ảnh `after.jpg` của Loạt k-1 làm ảnh TRƯỚC cho Loạt k.
///  * Xuất trực tiếp **file Word (`.docx`)** đúng mẫu theo loại súng/bài bắn
///    (gồm Họ và tên, Cấp bậc, Đơn vị + kết quả từng bia), kèm PDF và CSV.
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

  Future<void> _showWindowsExportDoneDialog(File file, String label) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.check_circle, color: AppTheme.olivePrimary),
            const SizedBox(width: 8),
            Expanded(child: Text('Đã xuất $label thành công')),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'File đã được lưu tại máy tính:',
              style: TextStyle(fontSize: 13, color: AppTheme.textMuted),
            ),
            const SizedBox(height: 8),
            SelectableText(
              file.path,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppTheme.heritageGold,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Đóng'),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              await Process.start('explorer.exe', ['/select,', file.path]);
            },
            icon: const Icon(Icons.folder_open, size: 18),
            label: const Text('Mở thư mục'),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Process.start('cmd', ['/c', 'start', '', file.path]);
            },
            icon: const Icon(Icons.open_in_new, size: 18),
            label: const Text('Mở file ngay'),
          ),
        ],
      ),
    );
  }

  Future<void> _export(String format) async {
    final s = _session;
    if (s == null) return;
    final rounds = ref.read(sessionRoundsProvider(s.id)).value ?? const [];
    final shooters = ref.read(shootersProvider).value ?? const [];
    if (rounds.isEmpty && format != 'word') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chưa có lượt bắn nào để xuất báo cáo.')),
      );
      return;
    }

    setState(() => _exporting = true);
    try {
      final data = await _buildExportable(rounds, shooters);
      if (format == 'word') {
        final wordSvc = ref.read(wordExportProvider);
        final spec = WordTemplateSpec.forSession(s);
        final file = await wordSvc.exportDocxFile(session: s, rounds: data);
        if (Platform.isWindows) {
          await _showWindowsExportDoneDialog(
            file,
            'file Word (${spec.displayName})',
          );
        } else {
          await wordSvc.shareDocx(
            file,
            subject: 'Danh sách điểm (${spec.displayName}) — ${s.name}',
          );
        }
      } else {
        final exportSvc = ref.read(reportExportProvider);
        final File file = format == 'csv'
            ? await exportSvc.exportCsvFile(session: s, rounds: data)
            : await exportSvc.exportPdfFile(session: s, rounds: data);
        if (Platform.isWindows) {
          await _showWindowsExportDoneDialog(
            file,
            format == 'csv' ? 'bảng điểm CSV' : 'báo cáo PDF',
          );
        } else {
          await exportSvc.shareFile(
            file,
            subject: 'Báo cáo TargetScore VN — ${s.name}',
          );
        }
      }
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
      if (r.afterImagePath != null)
        ('Ảnh SAU loạt ${r.seriesNumber}', r.afterImagePath!),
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

  String _formatShooterOption(Shooter sh) {
    final parts = <String>[
      if (sh.rank != null && sh.rank!.trim().isNotEmpty) sh.rank!.trim(),
      sh.fullName,
      if (sh.unit != null && sh.unit!.trim().isNotEmpty) '(${sh.unit!.trim()})',
    ];
    return parts.join(' ');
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
    final wordSpec = WordTemplateSpec.forSession(s);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const TrungDoanLogo(size: 26, showGoldRing: false),
            const SizedBox(width: 8),
            Expanded(
              child: Text(s.name, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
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
                if (v == 'word' || v == 'csv' || v == 'pdf') _export(v);
                if (v == 'delete') _deleteSession();
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'word',
                  child: ListTile(
                    leading: const Icon(
                      Icons.description,
                      color: AppTheme.skyAccent,
                    ),
                    title: Text('Xuất Word (${wordSpec.displayName})'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem(
                  value: 'pdf',
                  child: ListTile(
                    leading: Icon(Icons.picture_as_pdf),
                    title: Text('Xuất báo cáo PDF'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem(
                  value: 'csv',
                  child: ListTile(
                    leading: Icon(Icons.table_chart),
                    title: Text('Xuất bảng điểm CSV'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem(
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

          // Tổng hợp phân tích điểm & xếp loại cho toàn bộ xạ thủ trong buổi bắn.
          final analyzer = ref.read(roundAnalyzerProvider);
          final evalRows = rounds.isEmpty
              ? const <WordScoreRow>[]
              : ref.read(wordExportProvider).buildRows(
                    session: s,
                    spec: wordSpec,
                    rounds: [
                      for (final r in rounds)
                        ExportableRound(
                          round: r,
                          shooter:
                              r.shooterId == null ? null : shooterMap[r.shooterId],
                          analysis: analyzer.analyze(
                            template: _templateForRound(r),
                            holes: r.holes,
                            caliberMm: s.caliberMm,
                            rule: s.rule,
                            distanceM: s.distanceM,
                            declaredShots: r.declaredShots,
                          ),
                        ),
                    ],
                  );

          return ListView(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 96),
            children: [
              // Thông tin súng, bài bắn, nút xuất Word & chọn xạ thủ.
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (s.weapon != null)
                            Chip(
                              visualDensity: VisualDensity.compact,
                              avatar: const Icon(
                                Icons.gps_fixed,
                                size: 15,
                                color: AppTheme.heritageGold,
                              ),
                              label: Text(
                                s.weapon!.displayName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.heritageGold,
                                ),
                              ),
                            ),
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              '${slots.length} bia × ${RangeRules.shotsPerTarget} viên',
                            ),
                          ),
                          Chip(
                            visualDensity: VisualDensity.compact,
                            label: Text('Đã lưu $savedPhotosCount ảnh'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Cự ly ${s.distanceM.toStringAsFixed(0)} m • ${s.caliberName} • '
                        'Chu kỳ ${RangeRules.maxSeriesPerSheet} loạt/bia'
                        '${s.weatherNote != null ? ' • ${s.weatherNote}' : ''}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textMuted,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Thanh xuất báo cáo nổi bật — ưu tiên nút Xuất Word chuẩn đơn vị.
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            key: const ValueKey('btn_export_word'),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF2B6CB0),
                              foregroundColor: Colors.white,
                            ),
                            onPressed:
                                _exporting ? null : () => _export('word'),
                            icon: const Icon(Icons.description, size: 18),
                            label: Text('Xuất Word (${wordSpec.displayName})'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _exporting ? null : () => _export('pdf'),
                            icon: const Icon(Icons.picture_as_pdf, size: 17),
                            label: const Text('PDF'),
                          ),
                          OutlinedButton.icon(
                            onPressed: _exporting ? null : () => _export('csv'),
                            icon: const Icon(Icons.table_chart, size: 17),
                            label: const Text('CSV'),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<int?>(
                              initialValue: _selectedShooterId,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Xạ thủ loạt tiếp theo',
                                isDense: true,
                              ),
                              items: [
                                const DropdownMenuItem<int?>(
                                  value: null,
                                  child: Text('Không gán xạ thủ'),
                                ),
                                for (final sh in shooters)
                                  DropdownMenuItem<int?>(
                                    value: sh.id,
                                    child: Text(
                                      _formatShooterOption(sh),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (v) =>
                                  setState(() => _selectedShooterId = v),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.outlined(
                            tooltip: 'Quản lý xạ thủ (Họ tên, Cấp bậc, Đơn vị)',
                            icon: const Icon(Icons.person_add),
                            onPressed: () => context.push('/shooters'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Bảng theo dõi từng bia trong chu kỳ 10 loạt.
              Row(
                children: [
                  Container(
                    width: 4,
                    height: 16,
                    decoration: BoxDecoration(
                      color: AppTheme.heritageGold,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'MỤC TIÊU TRONG BÀI BẮN (10 LOẠT / TẤM BIA)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                        color: AppTheme.heritageGold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final prog in slotProgresses)
                _TargetSlotCard(
                  progress: prog,
                  onCapture: () => _startCaptureForSlot(prog),
                  onReplaceSheet: () => _confirmReplaceSheet(prog),
                ),

              if (evalRows.isNotEmpty) ...[
                const SizedBox(height: 14),
                _SessionGradingSummaryCard(rows: evalRows),
              ],

              const SizedBox(height: 16),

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
                  const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.circle, size: 9, color: Color(0xFFFF4D4D)),
                      SizedBox(width: 4),
                      Text('Mới  ', style: TextStyle(fontSize: 12)),
                      Icon(Icons.circle, size: 9, color: Color(0xFFFFD54F)),
                      SizedBox(width: 4),
                      Text('Cũ', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ],
              ),
              if (slots.length > 1) ...[
                const SizedBox(height: 8),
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
                              () => _filterSlotIndex = sl.slotIndex,
                            ),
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
                      style: TextStyle(color: AppTheme.textMuted),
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
              nextProg.needsNewSheet ? Icons.autorenew : Icons.camera_alt,
            ),
            label: Text(label),
          );
        },
      ),
    );
  }
}

/// Bảng phân tích & tổng hợp xếp loại của cả buổi bắn (xem trước cột XL & Ghi chú Word).
class _SessionGradingSummaryCard extends StatelessWidget {
  const _SessionGradingSummaryCard({required this.rows});

  final List<WordScoreRow> rows;

  Color _colorFor(ScoreGrade? g) {
    switch (g) {
      case ScoreGrade.excellent:
        return AppTheme.heritageGold;
      case ScoreGrade.goodPlus:
        return const Color(0xFF4DD0E1);
      case ScoreGrade.pass:
        return AppTheme.olivePrimary;
      case ScoreGrade.fail:
        return AppTheme.heritageCrimson;
      case null:
        return AppTheme.textMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = rows.length;
    final passed = rows.where((r) => r.grade?.isPassing == true).length;
    final excellent =
        rows.where((r) => r.grade == ScoreGrade.excellent).length;
    final goodPlus = rows.where((r) => r.grade == ScoreGrade.goodPlus).length;
    final passOnly = rows.where((r) => r.grade == ScoreGrade.pass).length;
    final failed = rows.where((r) => r.grade == ScoreGrade.fail).length;
    final passPct = total == 0 ? 0.0 : (passed * 100.0 / total);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.analytics_outlined,
                  color: AppTheme.heritageGold,
                  size: 19,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'PHÂN TÍCH & ĐÁNH GIÁ XẾP LOẠI',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: AppTheme.heritageGold,
                    ),
                  ),
                ),
                Text(
                  'Đạt: $passed/$total (${passPct.toStringAsFixed(0)}%)',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.olivePrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _CountBadge(
                  label: 'Giỏi: $excellent',
                  color: AppTheme.heritageGold,
                ),
                _CountBadge(
                  label: 'Khá giỏi: $goodPlus',
                  color: const Color(0xFF4DD0E1),
                ),
                _CountBadge(
                  label: 'Đạt: $passOnly',
                  color: AppTheme.olivePrimary,
                ),
                _CountBadge(
                  label: 'KĐ: $failed',
                  color: AppTheme.heritageCrimson,
                ),
              ],
            ),
            const Divider(height: 18),
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.rank.isEmpty
                                ? r.fullName
                                : '${r.rank} ${r.fullName}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            'Tổng: ${r.totalText.isEmpty ? '—' : r.totalText} • Ghi chú Word: "${r.noteText}"',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _colorFor(r.grade).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _colorFor(r.grade).withValues(alpha: 0.7),
                        ),
                      ),
                      child: Text(
                        r.ratingText.isEmpty ? '—' : r.ratingText,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: _colorFor(r.grade),
                        ),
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

class _CountBadge extends StatelessWidget {
  const _CountBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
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
    final slot = progress.slot;
    final full = progress.needsNewSheet;
    final hasRollingBase = !full &&
        progress.nextSeriesNumber > 1 &&
        progress.latestVerifiedRound?.afterImagePath != null;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: full
            ? const BorderSide(color: AppTheme.heritageGold, width: 1.6)
            : const BorderSide(color: AppTheme.borderSubtle, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${slot.displayName}  •  Tấm #${progress.currentSheet}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: slot.scoringMode == TargetScoringMode.ring5To10
                        ? AppTheme.heritageGoldSoft
                        : AppTheme.surfaceElevated,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: slot.scoringMode == TargetScoringMode.ring5To10
                          ? AppTheme.heritageGold.withValues(alpha: 0.6)
                          : AppTheme.borderSubtle,
                    ),
                  ),
                  child: Text(
                    slot.scoringMode.labelVi,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: slot.scoringMode == TargetScoringMode.ring5To10
                          ? AppTheme.heritageGold
                          : AppTheme.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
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
                            ? AppTheme.olivePrimary
                            : (i == progress.nextSeriesNumber && !full)
                                ? AppTheme.heritageGold.withValues(alpha: 0.55)
                                : AppTheme.surfaceDark,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              full
                  ? '⚠ Đã bắn đủ 10/10 loạt — Cần thay tấm bia giấy mới!'
                  : 'Tiến độ: ${progress.completedSeries}/10 loạt • '
                      'Lỗ cũ tích luỹ: ${progress.accumulatedOldHoles} (vàng) • '
                      'Ảnh đã lưu: ${progress.totalSavedSeriesCount}',
              style: TextStyle(
                fontSize: 12,
                color: full ? AppTheme.heritageGold : AppTheme.textMuted,
                fontWeight: full ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            if (hasRollingBase)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  '✓ Tự động lấy ảnh Loạt ${progress.completedSeries} làm ảnh nền — Loạt ${progress.nextSeriesNumber} chỉ cần chụp 1 ảnh.',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppTheme.olivePrimary,
                  ),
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
                            'Thay bia mới (Tấm #${progress.currentSheet + 1})',
                          ),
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
    final shooterLabel = shooter == null
        ? ''
        : [
            if (shooter!.rank != null && shooter!.rank!.isNotEmpty)
              shooter!.rank!,
            shooter!.fullName,
          ].join(' ');

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor:
              round.isVerified ? AppTheme.oliveDeep : AppTheme.heritageGoldSoft,
          foregroundColor:
              round.isVerified ? AppTheme.olivePrimary : AppTheme.heritageGold,
          child: Text(
            'L${round.seriesNumber}',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
        ),
        title: Text(
          '${round.targetSlotName ?? 'Bia chính'} (Tấm #${round.targetSheetNumber}) — $resultText',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        subtitle: Text(
          '${round.isVerified ? 'Đã chốt' : 'Nháp'} • '
          '${round.holes.length}/${round.declaredShots} lỗ mới'
          '${shooterLabel.isNotEmpty ? ' • $shooterLabel' : ''}'
          '${analysis.mpiOffset != null ? ' • ${ViFormatters.describeImpactOffset(analysis.mpiOffset!)}' : ''}',
          style: const TextStyle(fontSize: 12, color: AppTheme.textMuted),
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
