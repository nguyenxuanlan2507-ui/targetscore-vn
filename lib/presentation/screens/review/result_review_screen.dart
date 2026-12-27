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
import '../../../domain/entities/enums.dart';
import '../../../domain/entities/session_models.dart';
import '../../../domain/entities/target_template.dart';
import '../../../domain/scoring/round_analyzer.dart';
import '../../../domain/scoring/scored_shot.dart';
import '../../controllers/hitl_editor_controller.dart';
import '../../providers/providers.dart';
import '../../utils/vi_formatters.dart';

/// Màn hình Duyệt & Hiệu chỉnh Thủ công (Human-in-the-Loop):
///  * InteractiveViewer phóng to/thu nhỏ mượt ảnh bia đã nắn phẳng.
///  * Vẽ vòng lỗ đạn, `#1, #2...`, điểm, dấu thập đỏ MPI, vòng độ chụm ES.
///  * Màu trạng thái: Xanh lá (tin cậy cao), Vàng (chồng lỗ/tin cậy thấp),
///    Cam (liếm vạch/sát biên), Xanh dương (thủ công).
///  * Thêm lỗ mới, kéo di chuyển tâm lỗ (tính lại điểm & MOA thời gian thực),
///    xoá lỗ nhầm, tách làm 2 lỗ chồng, chỉnh 4 góc, chốt & lưu `VERIFIED`.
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

  Uint8List? _rectifiedBytes;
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
    final round = await ref.read(roundRepositoryProvider).getById(widget.roundId);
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

    final template = TargetTemplateJson.parse(session.templateJson);
    Uint8List? rectBytes;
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
      _rectifiedBytes = rectBytes;
      _imageSize = imgSz;
      _editor = editor;
      _loading = false;
    });
  }

  Future<void> _verifyAndSave() async {
    final editor = _editor;
    final round = _round;
    final template = _template;
    if (editor == null || round == null || template == null) return;

    setState(() => _saving = true);
    try {
      final state = editor.state;
      final a = state.analysis;

      // Render ảnh đã đánh dấu chính thức để lưu lịch sử & nhúng vào PDF.
      if (round.rectifiedImagePath != null &&
          File(round.rectifiedImagePath!).existsSync()) {
        final fullRect = await File(round.rectifiedImagePath!).readAsBytes();
        final marked = await MarkedTargetRenderer.renderInIsolate(
          rectifiedJpeg: fullRect,
          template: template,
          analysis: a,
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Đã chốt & lưu bảng điểm chính thức (${a.totalScore}/${a.maxPossibleScore} điểm).',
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
        body: const Center(child: Text('Không tìm thấy dữ liệu lượt bắn.')),
      );
    }

    final state = editor.state;
    final a = state.analysis;
    final selected = state.selectedHole;
    final hasOverlap = state.holes.any((h) => h.isSuspectedOverlap);

    return Scaffold(
      appBar: AppBar(
        title: Text('Lượt #${round.roundNumber} • ${a.totalScore}/${a.maxPossibleScore}đ'),
        actions: [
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
          // Các cảnh báo nghiệp vụ quân sự (lệch số viên, chồng lỗ, chưa hiệu chuẩn).
          if (!a.countCheck.isMatch || hasOverlap || template.requiresCalibration)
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
                      '⚠ Có vùng nghi vấn chồng lỗ (màu vàng). Chạm vào để "Tách làm 2 lỗ".',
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

          // Khu vực ảnh bia tương tác (zoom + chạm thêm/chọn/kéo lỗ đạn).
          Expanded(
            flex: 5,
            child: Container(
              color: Colors.black,
              width: double.infinity,
              child: LayoutBuilder(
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
                    maxScale: 6.0,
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
                              // Chạm vùng trống → thêm lỗ mới trực tiếp.
                              final mm = mapper.pixelToTargetMm(pos.dx, pos.dy);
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
          ),

          // Thanh công cụ thao tác nhanh cho lỗ đang chọn + chú giải màu.
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
            child: selected != null
                ? SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        Text(
                          'Đang chọn (${selected.xMm.toStringAsFixed(1)}, '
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
                          onPressed: () =>
                              setState(() => editor.splitHoleIntoTwo(selected.id)),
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
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Chạm trống: thêm lỗ • Chạm giữ & kéo: dời tâm • Chạm lỗ: xoá/tách',
                          style: TextStyle(fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
          ),

          // Chú giải màu + Thống kê đạn đạo trực tiếp.
          Expanded(
            flex: 4,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              children: [
                const Wrap(
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    _LegendDot(color: Colors.greenAccent, label: 'Tin cậy cao'),
                    _LegendDot(color: Colors.amber, label: 'Chồng lỗ/Thấp'),
                    _LegendDot(color: Colors.deepOrangeAccent, label: 'Liếm vạch'),
                    _LegendDot(color: Colors.lightBlueAccent, label: 'Thủ công'),
                    _LegendDot(color: Colors.redAccent, label: 'MPI'),
                  ],
                ),
                const SizedBox(height: 8),
                _BallisticsSummaryCard(analysis: a),
                const SizedBox(height: 8),
                Text(
                  'Chi tiết từng viên (${a.shots.length}/${round.declaredShots})',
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
                          '#${s.number}: ${s.isInnerTen ? '${s.score}X' : '${s.score}'}'
                          '${s.isLineBreaker ? ' •LV' : ''}'
                          '${s.hole.isSuspectedOverlap ? ' ⚠' : ''}',
                        ),
                        onSelected: (_) =>
                            setState(() => editor.selectHole(s.hole.id)),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // Nút chốt điểm chính thức (chỉ lưu VERIFIED khi người chấm bấm).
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
                  label: const Text('Chốt & Lưu Bảng Điểm'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BallisticsSummaryCard extends StatelessWidget {
  const _BallisticsSummaryCard({required this.analysis});

  final RoundAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final g = analysis.group;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 4,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(
                  'Tổng: ${analysis.totalScore}/${analysis.maxPossibleScore} điểm',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  'Vòng 10: ${analysis.tenCount} (X: ${analysis.innerTenCount})',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'MPI: ${analysis.mpiOffset == null ? '—' : ViFormatters.describeImpactOffset(analysis.mpiOffset!)}',
              style: const TextStyle(fontSize: 13),
            ),
            if (g != null)
              Text(
                'Độ chụm (ES): ${(g.extremeSpreadMm / 10).toStringAsFixed(2)} cm '
                '(${g.extremeSpreadMm.toStringAsFixed(1)} mm) • '
                '${analysis.extremeSpreadMoa!.toStringAsFixed(2)} MOA • '
                '${analysis.extremeSpreadMil!.toStringAsFixed(2)} MIL '
                '(@ ${analysis.distanceM.toStringAsFixed(0)}m)',
                style: const TextStyle(fontSize: 13),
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
          ],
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
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 11)),
      ],
    );
  }
}

class _TargetOverlayPainter extends CustomPainter {
  const _TargetOverlayPainter({
    required this.template,
    required this.analysis,
    required this.mapper,
    required this.selectedHoleId,
  });

  final TargetTemplate template;
  final RoundAnalysis analysis;
  final TargetCoordinateMapper mapper;
  final String? selectedHoleId;

  static Color _colorFor(ScoredShot s) {
    if (s.hole.source == HoleSource.manual) return Colors.lightBlueAccent;
    if (s.hole.isSuspectedOverlap || s.hole.confidence < 0.7) {
      return Colors.amber;
    }
    if (s.isLineBreaker || s.isNearBoundary) return Colors.deepOrangeAccent;
    return Colors.greenAccent;
  }

  @override
  void paint(Canvas canvas, Size size) {
    // 1. Vẽ vòng tròn độ chụm Extreme Spread (nếu >= 2 viên).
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

    // 2. Vẽ từng lỗ đạn + mã số + điểm.
    final holeRadiusPx = math.max(8.0, (analysis.caliberMm / 2) * mapper.pxPerMm);
    for (final s in analysis.shots) {
      final px = mapper.targetMmToPixel(s.hole.center);
      final center = Offset(px.x, px.y);
      final color = _colorFor(s);
      final isSelected = s.hole.id == selectedHoleId;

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
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = isSelected ? 3.0 : 2.0,
      );
      canvas.drawCircle(center, 2.5, Paint()..color = color);

      final label =
          '#${s.number}(${s.isInnerTen ? '${s.score}X' : '${s.score}'})';
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.bold,
            backgroundColor: Colors.black.withValues(alpha: 0.65),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, center + Offset(holeRadiusPx + 2, -holeRadiusPx - 6));
    }

    // 3. Dấu thập đỏ cho MPI.
    if (g != null) {
      final mp = mapper.targetMmToPixel(g.mpi);
      final o = Offset(mp.x, mp.y);
      final red = Paint()
        ..color = Colors.redAccent
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke;
      canvas.drawLine(o + const Offset(-12, 0), o + const Offset(12, 0), red);
      canvas.drawLine(o + const Offset(0, -12), o + const Offset(0, 12), red);
      canvas.drawCircle(o, 5, red);
    }
  }

  @override
  bool shouldRepaint(covariant _TargetOverlayPainter old) =>
      old.analysis != analysis || old.selectedHoleId != selectedHoleId;
}
