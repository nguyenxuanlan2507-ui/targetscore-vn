import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/geometry/point2d.dart';
import '../../../data/storage/image_storage_service.dart';
import '../../../data/templates/target_template_json.dart';
import '../../../data/vision/marked_target_renderer.dart';
import '../../../data/vision/perspective_rectifier.dart';
import '../../../domain/ballistics/sight_adjustment.dart';
import '../../../domain/entities/military_catalog.dart';
import '../../../domain/entities/session_models.dart';
import '../../../domain/entities/target_template.dart';
import '../../../domain/scoring/round_analyzer.dart';
import '../../../domain/scoring/score_evaluator.dart';
import '../../controllers/hitl_editor_controller.dart';
import '../../providers/providers.dart';
import '../../utils/vi_formatters.dart';

/// Màn hình Duyệt & Hiệu chỉnh Thủ công (Human-in-the-Loop):
///  * **Màu ĐỎ**: Lỗ đạn MỚI của loạt hiện tại.
///  * **Màu VÀNG**: Lỗ đạn CŨ từ các loạt trước trên cùng tấm bia (có chú thích).
///  * **Chức năng Soi Zoom 10x** kèm **so sánh ảnh TRƯỚC ↔ SAU** giúp người vận
///    hành soi cận cảnh xác nhận chắc chắn có bắn trúng hay không khi có nghi ngờ.
///  * Thêm lỗ mới, kéo di chuyển tâm lỗ, tách làm 2 lỗ, xoá lỗ nhầm, chỉnh 4 góc,
///    và chốt điểm `VERIFIED` (gợi ý tự chuyển sang bia kế tiếp trong cùng loạt).
class ResultReviewScreen extends ConsumerStatefulWidget {
  const ResultReviewScreen({super.key, required this.roundId});

  final int roundId;

  @override
  ConsumerState<ResultReviewScreen> createState() => _ResultReviewScreenState();
}

class _ResultReviewScreenState extends ConsumerState<ResultReviewScreen> {
  ShotRound? _round;
  ShootingSession? _session;
  TargetTemplate? _template;
  HitlEditorController? _editor;
  List<PreviousHole> _previousHoles = const [];

  Uint8List? _rectifiedBytes;
  Uint8List? _rectifiedBaselineBytes;
  Size _imageSize = const Size(1000, 1000);
  bool _loading = true;
  bool _saving = false;
  String? _draggingHoleId;

  final _transformCtrl = TransformationController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _transformCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final round =
        await ref.read(roundRepositoryProvider).getById(widget.roundId);
    if (round == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final session =
        await ref.read(sessionRepositoryProvider).getById(round.sessionId);
    if (session == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    final slot = session.courseSlots.firstWhere(
      (sl) => sl.slotIndex == round.targetSlotIndex,
      orElse: () => session.courseSlots.first,
    );
    final allTemplates = await ref.read(templateRepositoryProvider).loadAll();
    final template = allTemplates.firstWhere(
      (t) => t.id == slot.templateId,
      orElse: () => TargetTemplateJson.parse(session.templateJson),
    );

    final prevHoles = await ref.read(roundRepositoryProvider).loadPreviousHoles(
          sessionId: session.id,
          targetSheetNumber: round.targetSheetNumber,
          targetSlotIndex: round.targetSlotIndex,
          beforeSeriesNumber: round.seriesNumber,
        );

    Uint8List? rectBytes;
    Uint8List? rectBaseBytes;
    Size imgSz = Size(template.widthMm * 4, template.heightMm * 4);
    if (round.rectifiedImagePath != null) {
      final f = ImageStorageService.bestDisplayFile(round.rectifiedImagePath!);
      if (f.existsSync()) {
        rectBytes = await f.readAsBytes();
        final codec = await ui.instantiateImageCodec(rectBytes);
        final frame = await codec.getNextFrame();
        imgSz = Size(
          frame.image.width.toDouble(),
          frame.image.height.toDouble(),
        );
        frame.image.dispose();
        codec.dispose();
      }
      // Tìm ảnh nền đã nắn phẳng cùng thư mục để phục vụ so sánh Trước ↔ Sau trong Zoom 10x.
      final parentDir = File(round.rectifiedImagePath!).parent.path;
      final baseRectFile =
          File('$parentDir${Platform.pathSeparator}rectified_baseline.jpg');
      if (baseRectFile.existsSync()) {
        rectBaseBytes = await baseRectFile.readAsBytes();
      }
    }

    final clickSpec = (session.clickUnit != null && session.clickValue != null)
        ? SightClickSpec(
            unit: session.clickUnit!,
            valuePerClick: session.clickValue!,
          )
        : null;

    final editor = HitlEditorController(
      template: template,
      caliberMm: session.caliberMm,
      rule: session.rule,
      distanceM: session.distanceM,
      declaredShots: round.declaredShots,
      initialHoles: round.holes,
      clickSpec: clickSpec,
      analyzer: ref.read(roundAnalyzerProvider),
    );

    if (!mounted) return;
    setState(() {
      _round = round;
      _session = session;
      _template = template;
      _previousHoles = prevHoles;
      _rectifiedBytes = rectBytes;
      _rectifiedBaselineBytes = rectBaseBytes;
      _imageSize = imgSz;
      _editor = editor;
      _loading = false;
    });
  }

  Future<void> _openZoomInspector() async {
    final editor = _editor;
    final template = _template;
    final round = _round;
    if (editor == null || template == null || round == null) return;

    await showDialog<void>(
      context: context,
      useSafeArea: false,
      builder: (ctx) => _ZoomInspectDialog(
        template: template,
        editor: editor,
        previousHoles: _previousHoles,
        afterBytes: _rectifiedBytes,
        baselineBytes: _rectifiedBaselineBytes,
        imageSize: _imageSize,
        scoringMode: round.scoringMode,
        seriesNumber: round.seriesNumber,
        onChanged: () {
          if (mounted) setState(() {});
        },
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _verifyAndSave() async {
    final editor = _editor;
    final round = _round;
    final session = _session;
    final template = _template;
    if (editor == null || round == null || session == null || template == null) {
      return;
    }

    setState(() => _saving = true);
    try {
      final state = editor.state;
      final a = state.analysis;

      // Render ảnh đã đánh dấu chính thức (lỗ ĐỎ mới + lỗ VÀNG cũ + chú thích).
      if (round.rectifiedImagePath != null &&
          File(round.rectifiedImagePath!).existsSync()) {
        final fullRect = await File(round.rectifiedImagePath!).readAsBytes();
        final marked = await MarkedTargetRenderer.renderInIsolate(
          rectifiedJpeg: fullRect,
          template: template,
          analysis: a,
          previousHoles: _previousHoles,
          scoringMode: round.scoringMode,
          seriesNumber: round.seriesNumber,
        );
        final markedPath = await ref
            .read(imageStorageProvider)
            .saveImage(round.id, 'marked.jpg', marked);
        await ref
            .read(roundRepositoryProvider)
            .updateImages(round.id, markedImagePath: markedPath);
      }

      await ref.read(roundRepositoryProvider).verify(
            round.id,
            holes: state.holes,
            holeScores: [for (final s in a.shots) s.score],
            totalScore: a.totalScore,
            maxScore: a.maxPossibleScore,
            mpi: a.group?.mpi,
            extremeSpreadMm: a.group?.extremeSpreadMm,
          );

      if (!mounted) return;
      final hits = a.shots.where((s) => !s.isMiss).length;
      final summary = round.isHitMissMode
          ? 'Trúng $hits/${round.declaredShots} viên'
          : '${a.totalScore}/${a.maxPossibleScore} điểm';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã chốt ${round.targetSlotName ?? 'Bia'} — Loạt ${round.seriesNumber}/10 ($summary).',
          ),
        ),
      );
      context.go('/session/${round.sessionId}');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không lưu được bảng điểm: $e')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  TargetCoordinateMapper _mapperFor(Size canvasSize) {
    final t = _template!;
    final pxPerMm = canvasSize.width / t.widthMm;
    return TargetCoordinateMapper(
      template: t,
      widthPx: canvasSize.width.round(),
      heightPx: canvasSize.height.round(),
      pxPerMm: pxPerMm,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final editor = _editor;
    final round = _round;
    final session = _session;
    final template = _template;
    if (editor == null || round == null || session == null || template == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Duyệt kết quả')),
        body: const Center(child: Text('Không tìm thấy dữ liệu loạt bắn.')),
      );
    }

    final state = editor.state;
    final a = state.analysis;
    final selected = state.selectedHole;
    final hasOverlap = state.holes.any((h) => h.isSuspectedOverlap);
    final hasNearOld = state.holes.any((h) => h.isNearPreviousHole);
    final hits = a.shots.where((s) => !s.isMiss).length;
    final titleSummary = round.isHitMissMode
        ? 'Trúng $hits/${round.declaredShots}'
        : '${a.totalScore}/${a.maxPossibleScore}đ';

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${round.targetSlotName ?? 'Bia'} • L${round.seriesNumber}/10 ($titleSummary)',
          style: const TextStyle(fontSize: 16),
        ),
        actions: [
          IconButton(
            key: const ValueKey('btn_open_zoom_inspect'),
            tooltip: 'Soi Zoom 10x (Xác nhận trúng/trượt)',
            icon: const Icon(Icons.zoom_in),
            onPressed: _openZoomInspector,
          ),
          IconButton(
            tooltip: 'Đặt lại thu phóng',
            icon: const Icon(Icons.center_focus_strong),
            onPressed: () => _transformCtrl.value = Matrix4.identity(),
          ),
          IconButton(
            tooltip: 'Chỉnh lại 4 góc bia',
            icon: const Icon(Icons.crop_free),
            onPressed: () => context.push('/round/${round.id}/corners'),
          ),
        ],
      ),
      body: Column(
        children: [
          // Các cảnh báo nghiệp vụ quân sự.
          if (!a.countCheck.isMatch ||
              hasOverlap ||
              hasNearOld ||
              template.requiresCalibration)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              color: Colors.amber.withValues(alpha: 0.2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!a.countCheck.isMatch)
                    Text(
                      '⚠ ${ViFormatters.describeShotCountCheck(a.countCheck)}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  if (hasOverlap)
                    const Text(
                      '⚠ Có vùng nghi vấn chồng lỗ. Chạm vào để "Tách làm 2 lỗ" hoặc mở Soi Zoom 10x.',
                      style: TextStyle(fontSize: 12),
                    ),
                  if (hasNearOld)
                    const Text(
                      '⚠ Có lỗ mới sát vị trí lỗ cũ (vàng). Nên mở "Soi Zoom 10x" đối chiếu ảnh Trước/Sau.',
                      style: TextStyle(fontSize: 12),
                    ),
                  if (template.requiresCalibration)
                    Text(
                      '⚠ ${template.calibrationNote ?? 'Mẫu tham khảo - cần hiệu chuẩn số đo thực'}',
                      style: const TextStyle(fontSize: 12),
                    ),
                ],
              ),
            ),

          // Khu vực ảnh bia tương tác (zoom 0.8x–10x + chạm thêm/chọn/kéo lỗ đạn).
          Expanded(
            flex: 5,
            child: Container(
              color: Colors.black,
              width: double.infinity,
              child: Stack(
                children: [
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final fitted = applyBoxFit(
                        BoxFit.contain,
                        _imageSize,
                        constraints.biggest,
                      );
                      final displaySize = fitted.destination;
                      final mapper = _mapperFor(displaySize);

                      String? hitTestHole(Offset localPos) {
                        String? bestId;
                        var bestDist = 26.0;
                        for (final s in a.shots) {
                          final px = mapper.targetMmToPixel(s.hole.center);
                          final d = (Offset(px.x, px.y) - localPos).distance;
                          if (d < bestDist) {
                            bestDist = d;
                            bestId = s.hole.id;
                          }
                        }
                        return bestId;
                      }

                      return InteractiveViewer(
                        transformationController: _transformCtrl,
                        minScale: 0.8,
                        maxScale: 10.0,
                        panEnabled: _draggingHoleId == null,
                        scaleEnabled: _draggingHoleId == null,
                        child: Center(
                          child: SizedBox(
                            width: displaySize.width,
                            height: displaySize.height,
                            child: GestureDetector(
                              onTapUp: (details) {
                                final pos = details.localPosition;
                                final hit = hitTestHole(pos);
                                if (hit != null) {
                                  setState(() => editor.selectHole(hit));
                                } else {
                                  final mm =
                                      mapper.pixelToTargetMm(pos.dx, pos.dy);
                                  setState(() => editor.addHole(mm));
                                }
                              },
                              onLongPressStart: (details) {
                                final hit = hitTestHole(details.localPosition);
                                if (hit != null) {
                                  setState(() {
                                    editor.selectHole(hit);
                                    _draggingHoleId = hit;
                                  });
                                }
                              },
                              onLongPressMoveUpdate: (details) {
                                final id = _draggingHoleId;
                                if (id == null) return;
                                final mm = mapper.pixelToTargetMm(
                                  details.localPosition.dx,
                                  details.localPosition.dy,
                                );
                                setState(() => editor.moveHole(id, mm));
                              },
                              onLongPressEnd: (_) {
                                setState(() => _draggingHoleId = null);
                              },
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  if (_rectifiedBytes != null)
                                    Image.memory(
                                      _rectifiedBytes!,
                                      fit: BoxFit.fill,
                                      gaplessPlayback: true,
                                    )
                                  else
                                    Container(color: const Color(0xFF222222)),
                                  CustomPaint(
                                    painter: _TargetOverlayPainter(
                                      template: template,
                                      analysis: a,
                                      previousHoles: _previousHoles,
                                      scoringMode: round.scoringMode,
                                      mapper: mapper,
                                      selectedHoleId: state.selectedHoleId,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  // Nút nổi mở nhanh chế độ Soi Zoom 10x so sánh Trước/Sau.
                  Positioned(
                    right: 10,
                    bottom: 10,
                    child: FilledButton.tonalIcon(
                      onPressed: _openZoomInspector,
                      icon: const Icon(Icons.saved_search, size: 18),
                      label: const Text('Soi Zoom 10x'),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Thanh công cụ thao tác nhanh cho lỗ đang chọn.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
            child: selected != null
                ? SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        Text(
                          'Lỗ mới (${selected.xMm.toStringAsFixed(1)}, '
                          '${selected.yMm.toStringAsFixed(1)} mm) ',
                          style: const TextStyle(fontSize: 12),
                        ),
                        IconButton(
                          tooltip: 'Dịch trái 0.5mm',
                          icon: const Icon(Icons.arrow_left),
                          onPressed: () =>
                              setState(() => editor.nudgeSelected(-0.5, 0)),
                        ),
                        IconButton(
                          tooltip: 'Dịch phải 0.5mm',
                          icon: const Icon(Icons.arrow_right),
                          onPressed: () =>
                              setState(() => editor.nudgeSelected(0.5, 0)),
                        ),
                        IconButton(
                          tooltip: 'Dịch lên 0.5mm',
                          icon: const Icon(Icons.arrow_drop_up),
                          onPressed: () =>
                              setState(() => editor.nudgeSelected(0, 0.5)),
                        ),
                        IconButton(
                          tooltip: 'Dịch xuống 0.5mm',
                          icon: const Icon(Icons.arrow_drop_down),
                          onPressed: () =>
                              setState(() => editor.nudgeSelected(0, -0.5)),
                        ),
                        const SizedBox(width: 4),
                        FilledButton.tonalIcon(
                          key: const ValueKey('btn_split_hole'),
                          onPressed: () => setState(
                              () => editor.splitHoleIntoTwo(selected.id)),
                          icon: const Icon(Icons.call_split, size: 18),
                          label: const Text('Tách làm 2 lỗ'),
                        ),
                        const SizedBox(width: 6),
                        OutlinedButton.icon(
                          key: const ValueKey('btn_delete_hole'),
                          onPressed: () =>
                              setState(() => editor.deleteHole(selected.id)),
                          icon: const Icon(Icons.delete_outline,
                              size: 18, color: Colors.redAccent),
                          label: const Text('Xoá'),
                        ),
                      ],
                    ),
                  )
                : const Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Chạm trống: thêm lỗ mới • Giữ & kéo: dời tâm • Bấm "Soi Zoom 10x" để kiểm chứng trúng/trượt',
                          style: TextStyle(fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
          ),

          // Chú thích màu ĐỎ (mới) / VÀNG (cũ) + Thống kê trực tiếp.
          Expanded(
            flex: 4,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    _LegendDot(
                      color: const Color(0xFFFF3333),
                      label: 'ĐỎ: Lỗ mới (Loạt ${round.seriesNumber})',
                    ),
                    _LegendDot(
                      color: const Color(0xFFFFD600),
                      label: 'VÀNG: Lỗ cũ (${_previousHoles.length})',
                    ),
                    const _LegendDot(
                      color: Colors.cyanAccent,
                      label: 'MPI / Độ chụm',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _BallisticsSummaryCard(
                  analysis: a,
                  scoringMode: round.scoringMode,
                ),
                const SizedBox(height: 8),
                Text(
                  'Chi tiết các viên Loạt ${round.seriesNumber} (${a.shots.length}/${round.declaredShots})',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final s in a.shots)
                      ChoiceChip(
                        selected: s.hole.id == state.selectedHoleId,
                        label: Text(
                          round.isHitMissMode
                              ? '#${s.number}: ${s.isMiss ? 'Trượt' : 'Trúng'}'
                                  '${s.hole.isSuspectedOverlap ? ' ⚠Chồng' : ''}'
                                  '${s.hole.isNearPreviousHole ? ' ⚠Sát cũ' : ''}'
                              : '#${s.number}: ${s.isInnerTen ? '${s.score}X' : '${s.score}'}'
                                  '${s.isLineBreaker ? ' •LV' : ''}'
                                  '${s.hole.isSuspectedOverlap ? ' ⚠Chồng' : ''}'
                                  '${s.hole.isNearPreviousHole ? ' ⚠Sát cũ' : ''}',
                        ),
                        onSelected: (_) =>
                            setState(() => editor.selectHole(s.hole.id)),
                      ),
                  ],
                ),
                ],
              ),
            ),
          ),

          // Nút chốt điểm chính thức.
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: const ValueKey('btn_verify_round'),
                  onPressed: _saving ? null : _verifyAndSave,
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.verified),
                  label: Text(
                    'Chốt & Lưu Loạt ${round.seriesNumber}/${RangeRules.maxSeriesPerSheet}',
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Hộp thoại **Soi Zoom 10x** chuyên dụng giúp người vận hành soi cận cảnh,
/// so sánh chớp **Ảnh TRƯỚC ↔ Ảnh SAU** và xác nhận trực tiếp Trúng / Trượt /
/// Lỗ cũ / Thêm lỗ mới ngay khi có nghi ngờ.
class _ZoomInspectDialog extends StatefulWidget {
  const _ZoomInspectDialog({
    required this.template,
    required this.editor,
    required this.previousHoles,
    required this.afterBytes,
    required this.baselineBytes,
    required this.imageSize,
    required this.scoringMode,
    required this.seriesNumber,
    required this.onChanged,
  });

  final TargetTemplate template;
  final HitlEditorController editor;
  final List<PreviousHole> previousHoles;
  final Uint8List? afterBytes;
  final Uint8List? baselineBytes;
  final Size imageSize;
  final TargetScoringMode scoringMode;
  final int seriesNumber;
  final VoidCallback onChanged;

  @override
  State<_ZoomInspectDialog> createState() => _ZoomInspectDialogState();
}

class _ZoomInspectDialogState extends State<_ZoomInspectDialog> {
  final _ctrl = TransformationController();
  double _zoom = 2.5;
  double _beforeBlend = 0.0; // 0 = ảnh SAU, 1 = ảnh TRƯỚC
  bool _showOverlay = true;
  bool _tapToAdd = false;

  @override
  void initState() {
    super.initState();
    _ctrl.value = Matrix4.diagonal3Values(_zoom, _zoom, 1.0);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _setZoom(double scale) {
    final clamped = scale.clamp(1.0, 10.0);
    setState(() {
      _zoom = clamped;
      final cur = _ctrl.value.getTranslation();
      _ctrl.value = Matrix4.identity()
        ..translateByDouble(cur.x, cur.y, 0.0, 1.0)
        ..scaleByDouble(clamped, clamped, 1.0, 1.0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.editor.state;
    final a = state.analysis;
    final selected = state.selectedHole;
    final hasBefore = widget.baselineBytes != null;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(
          'Soi Zoom xác nhận (${_zoom.toStringAsFixed(1)}x)',
          style: const TextStyle(fontSize: 16),
        ),
        actions: [
          IconButton(
            tooltip: _showOverlay ? 'Ẩn vòng đánh dấu' : 'Hiện vòng đánh dấu',
            icon: Icon(_showOverlay ? Icons.visibility : Icons.visibility_off),
            onPressed: () => setState(() => _showOverlay = !_showOverlay),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Xong'),
          ),
        ],
      ),
      body: Column(
        children: [
          // Khung ảnh phóng đại lên tới 10x.
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final fitted = applyBoxFit(
                  BoxFit.contain,
                  widget.imageSize,
                  constraints.biggest,
                );
                final displaySize = fitted.destination;
                final pxPerMm = displaySize.width / widget.template.widthMm;
                final mapper = TargetCoordinateMapper(
                  template: widget.template,
                  widthPx: displaySize.width.round(),
                  heightPx: displaySize.height.round(),
                  pxPerMm: pxPerMm,
                );

                String? hitTest(Offset p) {
                  String? best;
                  var dist = 24.0;
                  for (final s in a.shots) {
                    final sp = mapper.targetMmToPixel(s.hole.center);
                    final d = (Offset(sp.x, sp.y) - p).distance;
                    if (d < dist) {
                      dist = d;
                      best = s.hole.id;
                    }
                  }
                  return best;
                }

                return InteractiveViewer(
                  transformationController: _ctrl,
                  minScale: 1.0,
                  maxScale: 10.0,
                  onInteractionUpdate: (_) {
                    final s = _ctrl.value.getMaxScaleOnAxis();
                    if ((s - _zoom).abs() > 0.05) {
                      setState(() => _zoom = s.clamp(1.0, 10.0));
                    }
                  },
                  child: Center(
                    child: SizedBox(
                      width: displaySize.width,
                      height: displaySize.height,
                      child: GestureDetector(
                        onTapUp: (d) {
                          final hit = hitTest(d.localPosition);
                          if (hit != null && !_tapToAdd) {
                            setState(() => widget.editor.selectHole(hit));
                            widget.onChanged();
                          } else if (_tapToAdd) {
                            final mm = mapper.pixelToTargetMm(
                              d.localPosition.dx,
                              d.localPosition.dy,
                            );
                            setState(() {
                              widget.editor.addHole(mm);
                              _tapToAdd = false;
                            });
                            widget.onChanged();
                          }
                        },
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (widget.afterBytes != null)
                              Image.memory(
                                widget.afterBytes!,
                                fit: BoxFit.fill,
                                gaplessPlayback: true,
                              ),
                            if (hasBefore && _beforeBlend > 0.01)
                              Opacity(
                                opacity: _beforeBlend,
                                child: Image.memory(
                                  widget.baselineBytes!,
                                  fit: BoxFit.fill,
                                  gaplessPlayback: true,
                                ),
                              ),
                            if (_showOverlay)
                              CustomPaint(
                                painter: _TargetOverlayPainter(
                                  template: widget.template,
                                  analysis: a,
                                  previousHoles: widget.previousHoles,
                                  scoringMode: widget.scoringMode,
                                  mapper: mapper,
                                  selectedHoleId: state.selectedHoleId,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Bảng điều khiển Soi Zoom & Xác nhận trực tiếp.
          Container(
            color: Theme.of(context).colorScheme.surface,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Các mức zoom nhanh 1x - 10x.
                  Row(
                    children: [
                      const Text('Zoom:', style: TextStyle(fontSize: 12)),
                      const SizedBox(width: 6),
                      for (final z in const [1.0, 2.5, 5.0, 8.0, 10.0])
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              '${z == z.roundToDouble() ? z.toInt() : z}x',
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            selected: (_zoom - z).abs() < 0.4,
                            onSelected: (_) => _setZoom(z),
                          ),
                        ),
                    ],
                  ),
                  // Thanh gạt đối chiếu ảnh SAU ↔ TRƯỚC để kiểm chứng lỗ mới.
                  if (hasBefore)
                    Row(
                      children: [
                        const Text('SAU', style: TextStyle(fontSize: 11.5)),
                        Expanded(
                          child: Slider(
                            value: _beforeBlend,
                            min: 0.0,
                            max: 1.0,
                            onChanged: (v) => setState(() => _beforeBlend = v),
                          ),
                        ),
                        const Text('TRƯỚC', style: TextStyle(fontSize: 11.5)),
                        const SizedBox(width: 6),
                        OutlinedButton(
                          onPressed: () => setState(
                            () => _beforeBlend = _beforeBlend > 0.5 ? 0.0 : 1.0,
                          ),
                          child: Text(
                            _beforeBlend > 0.5 ? 'Xem SAU' : 'Chớp TRƯỚC',
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                      ],
                    ),
                  // Hành động xác nhận trúng / trượt / thêm / xoá ngay trong chế độ soi.
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      FilterChip(
                        selected: _tapToAdd,
                        avatar: const Icon(Icons.add_circle_outline, size: 18),
                        label: Text(
                          _tapToAdd
                              ? 'Đang bật: Chạm ảnh để chấm lỗ MỚI'
                              : '+ Chấm thêm lỗ trúng',
                        ),
                        onSelected: (v) => setState(() => _tapToAdd = v),
                      ),
                      if (selected != null) ...[
                        FilledButton.tonalIcon(
                          onPressed: () {
                            setState(() {
                              widget.editor.moveHole(
                                selected.id,
                                selected.center,
                              );
                            });
                            widget.onChanged();
                          },
                          icon: const Icon(Icons.check_circle, size: 18),
                          label: const Text('Xác nhận TRÚNG'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            setState(() {
                              widget.editor.deleteHole(selected.id);
                            });
                            widget.onChanged();
                          },
                          icon: const Icon(Icons.close,
                              size: 18, color: Colors.redAccent),
                          label: const Text('Bỏ (Trượt / Lỗ cũ)'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BallisticsSummaryCard extends StatelessWidget {
  const _BallisticsSummaryCard({
    required this.analysis,
    required this.scoringMode,
  });

  final RoundAnalysis analysis;
  final TargetScoringMode scoringMode;

  Color _gradeColor(ScoreGrade grade) {
    switch (grade) {
      case ScoreGrade.excellent:
        return const Color(0xFFE9BE4C);
      case ScoreGrade.goodPlus:
        return const Color(0xFF4DD0E1);
      case ScoreGrade.pass:
        return const Color(0xFF66BB6A);
      case ScoreGrade.fail:
        return const Color(0xFFFF6B6B);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = analysis.group;
    final hits = analysis.shots.where((s) => !s.isMiss).length;
    final isHitMiss = scoringMode == TargetScoringMode.hitMiss;
    final eval = ScoreEvaluator.evaluateRound(
      analysis: analysis,
      scoringMode: scoringMode,
    );
    final gradeColor = _gradeColor(eval.grade);
    final dist = eval.distribution;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Hàng 1: Điểm số + Huy hiệu xếp loại + Ghi chú Word.
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  isHitMiss
                      ? 'Kết quả: Trúng $hits/${analysis.countCheck.declared} viên'
                      : 'Tổng: ${analysis.totalScore}/${analysis.maxPossibleScore} điểm',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: gradeColor.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: gradeColor),
                  ),
                  child: Text(
                    'Xếp loại: ${eval.grade.labelVi}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: gradeColor,
                    ),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: (eval.grade.isPassing ? Colors.green : Colors.red)
                        .withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Ghi chú Word: ${eval.grade.wordNote}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: eval.grade.isPassing
                          ? Colors.greenAccent.shade200
                          : Colors.redAccent.shade100,
                    ),
                  ),
                ),
              ],
            ),

            // Hàng 2: Phân bố từng viên theo mức (5–6 Đạt, 7–8 Khá giỏi, 9–10 Giỏi).
            if (dist != null) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  _MiniGradePill(
                    label: 'Giỏi (9–10): ${dist.excellentCount}',
                    color: const Color(0xFFE9BE4C),
                  ),
                  _MiniGradePill(
                    label: 'Khá giỏi (7–8): ${dist.goodPlusCount}',
                    color: const Color(0xFF4DD0E1),
                  ),
                  _MiniGradePill(
                    label: 'Đạt (5–6): ${dist.passCount}',
                    color: const Color(0xFF66BB6A),
                  ),
                  if (dist.failCount > 0)
                    _MiniGradePill(
                      label: 'KĐ (<5): ${dist.failCount}',
                      color: const Color(0xFFFF6B6B),
                    ),
                ],
              ),
            ],

            const SizedBox(height: 8),
            Text(
              'MPI: ${analysis.mpiOffset == null ? '—' : ViFormatters.describeImpactOffset(analysis.mpiOffset!)}'
              '${!isHitMiss ? '  •  Vòng 10: ${analysis.tenCount} (X: ${analysis.innerTenCount})' : ''}',
              style: const TextStyle(fontSize: 12.5),
            ),
            if (g != null)
              Text(
                'Độ chụm (ES): ${(g.extremeSpreadMm / 10).toStringAsFixed(2)} cm '
                '(${analysis.extremeSpreadMoa!.toStringAsFixed(2)} MOA / '
                '${analysis.extremeSpreadMil!.toStringAsFixed(2)} MIL)'
                '${g.shotCount >= 2 ? ' • Tản X/Y: ${(g.horizontalSpreadMm / 10).toStringAsFixed(1)}/${(g.verticalSpreadMm / 10).toStringAsFixed(1)} cm' : ''}',
                style: const TextStyle(fontSize: 12.5),
              ),
            if (analysis.sightCorrection != null) ...[
              const SizedBox(height: 4),
              Text(
                ViFormatters.describeSightCorrection(analysis.sightCorrection!),
                style: TextStyle(
                  fontSize: 12.5,
                  color: Theme.of(context).colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],

            // Phân tích & nhận xét kỹ thuật bắn tự động.
            if (eval.insights.isNotEmpty) ...[
              const Divider(height: 16),
              const Text(
                'Phân tích & Đánh giá kỹ thuật:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              for (final tip in eval.insights)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    '• $tip',
                    style: const TextStyle(fontSize: 12, height: 1.35),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MiniGradePill extends StatelessWidget {
  const _MiniGradePill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 11,
          height: 11,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white54, width: 0.8),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

/// Vẽ vòng đánh dấu trực tiếp trên ảnh bia:
///  * **Màu VÀNG**: Lỗ đạn CŨ từ các loạt trước (`L1`, `L2`...).
///  * **Màu ĐỎ**: Lỗ đạn MỚI của loạt hiện tại (`#1`, `#2`, `#3`...).
///  * **Màu Xanh lơ**: Dấu thập MPI và vòng tròn độ chụm Extreme Spread.
class _TargetOverlayPainter extends CustomPainter {
  const _TargetOverlayPainter({
    required this.template,
    required this.analysis,
    required this.previousHoles,
    required this.scoringMode,
    required this.mapper,
    required this.selectedHoleId,
  });

  final TargetTemplate template;
  final RoundAnalysis analysis;
  final List<PreviousHole> previousHoles;
  final TargetScoringMode scoringMode;
  final TargetCoordinateMapper mapper;
  final String? selectedHoleId;

  static const Color _newRed = Color(0xFFFF2E2E);
  static const Color _oldYellow = Color(0xFFFFD600);

  @override
  void paint(Canvas canvas, Size size) {
    final holeRadiusPx =
        math.max(8.0, (analysis.caliberMm / 2) * mapper.pxPerMm);

    // 1. Vẽ LỖ CŨ (loạt trước) bằng MÀU VÀNG.
    for (final prev in previousHoles) {
      final px = mapper.targetMmToPixel(Point2D(prev.xMm, prev.yMm));
      final center = Offset(px.x, px.y);
      canvas.drawCircle(
        center,
        holeRadiusPx,
        Paint()
          ..color = _oldYellow.withValues(alpha: 0.22)
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        center,
        holeRadiusPx,
        Paint()
          ..color = _oldYellow
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0,
      );
      canvas.drawCircle(center, 2.2, Paint()..color = _oldYellow);

      final tp = TextPainter(
        text: TextSpan(
          text: 'Cũ L${prev.seriesNumber}',
          style: TextStyle(
            color: _oldYellow,
            fontSize: 10,
            fontWeight: FontWeight.bold,
            backgroundColor: Colors.black.withValues(alpha: 0.65),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, center + Offset(holeRadiusPx + 2, 2));
    }

    // 2. Vẽ vòng tròn độ chụm Extreme Spread (loạt hiện tại, >= 2 viên).
    final g = analysis.group;
    if (g != null && g.spreadPair != null && analysis.shots.length >= 2) {
      final (i, j) = g.spreadPair!;
      final a = analysis.shots[i].hole.center;
      final b = analysis.shots[j].hole.center;
      final mid = mapper.targetMmToPixel(
        Point2D((a.x + b.x) / 2, (a.y + b.y) / 2),
      );
      final radiusPx = (g.extremeSpreadMm / 2) * mapper.pxPerMm;
      canvas.drawCircle(
        Offset(mid.x, mid.y),
        radiusPx,
        Paint()
          ..color = Colors.cyanAccent.withValues(alpha: 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    // 3. Vẽ LỖ MỚI (loạt hiện tại) bằng MÀU ĐỎ.
    for (final s in analysis.shots) {
      final px = mapper.targetMmToPixel(s.hole.center);
      final center = Offset(px.x, px.y);
      final isSelected = s.hole.id == selectedHoleId;
      final hasWarn = s.hole.isSuspectedOverlap || s.hole.isNearPreviousHole;

      if (isSelected) {
        canvas.drawCircle(
          center,
          holeRadiusPx + 6,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.35)
            ..style = PaintingStyle.fill,
        );
      }
      canvas.drawCircle(
        center,
        holeRadiusPx,
        Paint()
          ..color = _newRed.withValues(alpha: 0.25)
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        center,
        holeRadiusPx,
        Paint()
          ..color = _newRed
          ..style = PaintingStyle.stroke
          ..strokeWidth = isSelected ? 3.2 : 2.4,
      );
      canvas.drawCircle(center, 2.8, Paint()..color = _newRed);

      final scoreTag = scoringMode == TargetScoringMode.hitMiss
          ? (s.isMiss ? 'Trượt' : 'Trúng')
          : (s.isInnerTen ? '${s.score}X' : '${s.score}');
      final label = '#${s.number}($scoreTag)${hasWarn ? '!' : ''}';
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            backgroundColor: _newRed.withValues(alpha: 0.85),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, center + Offset(holeRadiusPx + 2, -holeRadiusPx - 8));
    }

    // 4. Dấu thập xanh lơ cho MPI.
    if (g != null) {
      final mp = mapper.targetMmToPixel(g.mpi);
      final o = Offset(mp.x, mp.y);
      final cyan = Paint()
        ..color = Colors.cyanAccent
        ..strokeWidth = 2.2
        ..style = PaintingStyle.stroke;
      canvas.drawLine(o + const Offset(-11, 0), o + const Offset(11, 0), cyan);
      canvas.drawLine(o + const Offset(0, -11), o + const Offset(0, 11), cyan);
      canvas.drawCircle(o, 4.5, cyan);
    }
  }

  @override
  bool shouldRepaint(covariant _TargetOverlayPainter old) =>
      old.analysis != analysis ||
      old.selectedHoleId != selectedHoleId ||
      old.previousHoles != previousHoles;
}
