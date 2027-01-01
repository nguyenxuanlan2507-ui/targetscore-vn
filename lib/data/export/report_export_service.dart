import 'dart:io';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../domain/ballistics/sight_adjustment.dart';
import '../../domain/entities/enums.dart';
import '../../domain/entities/session_models.dart';
import '../../domain/entities/target_template.dart';
import '../../domain/scoring/round_analyzer.dart';
import '../../presentation/utils/vi_formatters.dart';
import '../templates/target_template_json.dart';

/// Dữ liệu đã tính cho một lượt bắn để xuất báo cáo.
class ExportableRound {
  const ExportableRound({
    required this.round,
    required this.analysis,
    this.shooter,
    this.markedImageBytes,
  });

  final ShotRound round;
  final RoundAnalysis analysis;
  final Shooter? shooter;
  final Uint8List? markedImageBytes;
}

typedef FontBytesLoader = Future<ByteData> Function(String assetPath);

/// Xuất báo cáo buổi bắn ra CSV và PDF (100% offline, hỗ trợ tiếng Việt có dấu)
/// và chia sẻ qua Share Sheet của thiết bị.
class ReportExportService {
  ReportExportService({
    Future<Directory> Function()? tempDirectoryProvider,
    FontBytesLoader? loadFontAsset,
  })  : _tempDirectoryProvider = tempDirectoryProvider ?? getTemporaryDirectory,
        _loadFontAsset = loadFontAsset ?? rootBundle.load;

  final Future<Directory> Function() _tempDirectoryProvider;
  final FontBytesLoader _loadFontAsset;

  /// Tạo chuỗi CSV (UTF-8 kèm BOM `\uFEFF` để Excel mở đúng dấu tiếng Việt).
  String buildCsvString({
    required ShootingSession session,
    required List<ExportableRound> rounds,
  }) {
    final rows = <List<dynamic>>[
      [
        'Buổi bắn',
        'Loại súng',
        'Bài bắn',
        'Cự ly (m)',
        'Cỡ đạn',
        'Luật chấm',
        'Thời tiết',
        'Tấm bia #',
        'Loạt #/10',
        'Mục tiêu',
        'Chế độ',
        'Xạ thủ',
        'Cấp bậc',
        'Đơn vị',
        'Trạng thái',
        'Số viên khai báo',
        'Số lỗ mới',
        'Kết quả / Điểm',
        'Điểm tối đa',
        'Vòng 10',
        'Tâm X',
        'Trượt',
        'MPI X (cm)',
        'MPI Y (cm)',
        'Hướng lệch MPI',
        'Độ chụm ES (cm)',
        'Độ chụm (MOA)',
        'Độ chụm (MIL)',
        'Chi tiết từng viên',
      ],
    ];

    for (final item in rounds) {
      final a = item.analysis;
      final g = a.group;
      final shooterName = item.shooter == null
          ? 'Chưa chọn'
          : '${item.shooter!.code} - ${item.shooter!.fullName}';
      final shotScores = a.shots
          .map((s) {
            if (item.round.isHitMissMode) {
              return s.isMiss ? 'Trượt' : 'Trúng';
            }
            return s.isInnerTen ? '${s.score}X' : '${s.score}';
          })
          .join(' | ');

      rows.add([
        session.name,
        session.weapon?.displayName ?? '',
        session.courseCode ?? '',
        session.distanceM.toStringAsFixed(0),
        '${session.caliberName} (${session.caliberMm} mm)',
        session.rule.labelVi,
        session.weatherNote ?? '',
        item.round.targetSheetNumber,
        item.round.seriesNumber,
        item.round.targetSlotName ?? 'Bia chính',
        item.round.scoringMode.labelVi,
        shooterName,
        item.shooter?.rank ?? '',
        item.shooter?.unit ?? '',
        item.round.isVerified ? 'Đã chốt (VERIFIED)' : 'Nháp (DRAFT)',
        item.round.declaredShots,
        a.shots.length,
        item.round.isHitMissMode
            ? 'Trúng ${a.shots.where((s) => !s.isMiss).length}/${item.round.declaredShots}'
            : a.totalScore,
        a.maxPossibleScore,
        a.tenCount,
        a.innerTenCount,
        a.missCount,
        g == null ? '' : (g.mpi.x / 10).toStringAsFixed(2),
        g == null ? '' : (g.mpi.y / 10).toStringAsFixed(2),
        a.mpiOffset == null ? '' : ViFormatters.describeImpactOffset(a.mpiOffset!),
        g == null ? '' : (g.extremeSpreadMm / 10).toStringAsFixed(2),
        a.extremeSpreadMoa == null ? '' : a.extremeSpreadMoa!.toStringAsFixed(2),
        a.extremeSpreadMil == null ? '' : a.extremeSpreadMil!.toStringAsFixed(2),
        shotScores,
      ]);
    }

    return '\uFEFF${excel.encode(rows)}';
  }

  /// Ghi file CSV tạm và trả về [File].
  Future<File> exportCsvFile({
    required ShootingSession session,
    required List<ExportableRound> rounds,
  }) async {
    final dir = await _tempDirectoryProvider();
    final safeName = _sanitizeFileName(session.name);
    final file = File(
      '${dir.path}${Platform.pathSeparator}TargetScore_${safeName}_s${session.id}.csv',
    );
    final content = buildCsvString(session: session, rounds: rounds);
    await file.writeAsString(content, flush: true);
    return file;
  }

  /// Tạo bytes PDF hoàn chỉnh (nhúng font Roboto tiếng Việt + ảnh đánh dấu +
  /// bảng điểm + biểu đồ tóm tắt MPI/MOA).
  Future<Uint8List> buildPdfBytes({
    required ShootingSession session,
    required List<ExportableRound> rounds,
  }) async {
    final regularData = await _loadFontAsset('assets/fonts/Roboto-Regular.ttf');
    final boldData = await _loadFontAsset('assets/fonts/Roboto-Bold.ttf');
    final fontRegular = pw.Font.ttf(regularData);
    final fontBold = pw.Font.ttf(boldData);

    pw.MemoryImage? logoImage;
    try {
      final logoData =
          await _loadFontAsset('assets/images/logo_trung_doan_3.png');
      logoImage = pw.MemoryImage(
        logoData.buffer.asUint8List(logoData.offsetInBytes, logoData.lengthInBytes),
      );
    } catch (_) {
      logoImage = null;
    }

    final TargetTemplate template = TargetTemplateJson.parse(session.templateJson);
    final theme = pw.ThemeData.withFont(base: fontRegular, bold: fontBold);
    final doc = pw.Document(
      theme: theme,
      title: 'Báo cáo bắn súng — ${session.name}',
      author: 'TargetScore VN (Offline)',
    );

    // Trang 1: Tổng quan buổi bắn + bảng các lượt + biểu đồ tóm tắt điểm & MOA.
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (ctx) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Row(
              children: [
                if (logoImage != null) ...[
                  pw.Image(logoImage, width: 22, height: 22),
                  pw.SizedBox(width: 6),
                ],
                pw.Text(
                  'TRUNG ĐOÀN 3 — TARGETSCORE VN — BÁO CÁO KẾT QUẢ BẮN',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10.5),
                ),
              ],
            ),
            pw.Text(
              'Trang ${ctx.pageNumber}/${ctx.pagesCount}',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
            ),
          ],
        ),
        build: (ctx) => [
          pw.SizedBox(height: 8),
          pw.Text(
            session.name,
            style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Ngày tạo: ${_fmtDate(session.createdAt)}  •  Cự ly: ${session.distanceM.toStringAsFixed(0)} m  •  Cỡ đạn: ${session.caliberName}',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey800),
          ),
          pw.Text(
            'Mẫu bia: ${template.name}  •  Luật: ${session.rule.labelVi}',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey800),
          ),
          if (session.weatherNote != null && session.weatherNote!.trim().isNotEmpty)
            pw.Text(
              'Điều kiện thời tiết: ${session.weatherNote}',
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey800),
            ),
          if (template.requiresCalibration)
            pw.Container(
              margin: const pw.EdgeInsets.only(top: 6),
              padding: const pw.EdgeInsets.all(6),
              decoration: pw.BoxDecoration(
                color: PdfColors.amber50,
                border: pw.Border.all(color: PdfColors.amber700),
              ),
              child: pw.Text(
                'Lưu ý mẫu bia: ${template.calibrationNote ?? 'Mẫu tham khảo - cần hiệu chuẩn số đo thực'}',
                style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
              ),
            ),
          pw.SizedBox(height: 14),
          pw.Text(
            '1. Bảng tổng hợp các lượt bắn',
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          if (rounds.isEmpty)
            pw.Text('Chưa có lượt bắn nào trong buổi này.')
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
              headers: const [
                'Lượt',
                'Xạ thủ',
                'Cấp bậc / ĐV',
                'Trạng thái',
                'Điểm',
                '10 / X',
                'MPI (cm)',
                'ES (cm)',
                'MOA / MIL',
              ],
              data: [
                for (final r in rounds)
                  [
                    '#${r.round.roundNumber}',
                    r.shooter?.fullName ?? '—',
                    [
                      if (r.shooter?.rank != null && r.shooter!.rank!.isNotEmpty)
                        r.shooter!.rank!,
                      if (r.shooter?.unit != null && r.shooter!.unit!.isNotEmpty)
                        r.shooter!.unit!,
                    ].join(' • '),
                    r.round.isVerified ? 'Đã chốt' : 'Nháp',
                    '${r.analysis.totalScore}/${r.analysis.maxPossibleScore}',
                    '${r.analysis.tenCount} / ${r.analysis.innerTenCount}',
                    r.analysis.mpiOffset == null
                        ? '—'
                        : ViFormatters.describeImpactOffset(r.analysis.mpiOffset!),
                    r.analysis.group == null
                        ? '—'
                        : (r.analysis.group!.extremeSpreadMm / 10).toStringAsFixed(1),
                    r.analysis.extremeSpreadMoa == null
                        ? '—'
                        : '${r.analysis.extremeSpreadMoa!.toStringAsFixed(2)} / '
                            '${r.analysis.extremeSpreadMil!.toStringAsFixed(2)}',
                  ],
              ],
            ),
          if (rounds.isNotEmpty) ...[
            pw.SizedBox(height: 16),
            pw.Text(
              '2. Biểu đồ tóm tắt điểm số & độ chụm (MOA)',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            _buildSummaryBars(rounds),
          ],
        ],
      ),
    );

    // Các trang chi tiết cho từng lượt bắn (ảnh bia đánh dấu + bảng từng viên).
    for (final item in rounds) {
      final a = item.analysis;
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(28),
          build: (ctx) => [
            pw.Text(
              'Chi tiết Lượt #${item.round.roundNumber}'
              '${item.shooter != null ? ' — ${item.shooter!.fullName} (${item.shooter!.code})' : ''}',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Trạng thái: ${item.round.isVerified ? 'ĐÃ CHỐT (VERIFIED)' : 'NHÁP (CHƯA CHỐT)'}  •  '
              'Tổng điểm: ${a.totalScore}/${a.maxPossibleScore}  •  '
              'Số viên: ${a.shots.length}/${item.round.declaredShots}',
              style: const pw.TextStyle(fontSize: 10),
            ),
            pw.SizedBox(height: 10),
            if (item.markedImageBytes != null && item.markedImageBytes!.isNotEmpty)
              pw.Center(
                child: pw.Container(
                  height: 290,
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.grey400),
                  ),
                  child: pw.Image(
                    pw.MemoryImage(item.markedImageBytes!),
                    fit: pw.BoxFit.contain,
                  ),
                ),
              ),
            pw.SizedBox(height: 10),
            pw.Container(
              padding: const pw.EdgeInsets.all(8),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey100,
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Thống kê đạn đạo (cự ly ${a.distanceM.toStringAsFixed(0)} m)',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    '• Điểm chạm trung bình (MPI): '
                    '${a.mpiOffset == null ? 'Không đủ dữ liệu' : ViFormatters.describeImpactOffset(a.mpiOffset!)}',
                    style: const pw.TextStyle(fontSize: 9.5),
                  ),
                  if (a.group != null)
                    pw.Text(
                      '• Độ chụm (Extreme Spread): ${(a.group!.extremeSpreadMm / 10).toStringAsFixed(2)} cm '
                      '(${a.group!.extremeSpreadMm.toStringAsFixed(1)} mm)  =  '
                      '${a.extremeSpreadMoa!.toStringAsFixed(2)} MOA  /  '
                      '${a.extremeSpreadMil!.toStringAsFixed(2)} MIL',
                      style: const pw.TextStyle(fontSize: 9.5),
                    ),
                  if (a.sightCorrection != null)
                    pw.Text(
                      '• Gợi ý chỉnh thước ngắm: ${ViFormatters.describeSightCorrection(a.sightCorrection!)}',
                      style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
                    )
                  else
                    pw.Text(
                      '• Ghi chú: ${SightCorrection.disclaimerVi}.',
                      style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
                    ),
                ],
              ),
            ),
            pw.SizedBox(height: 10),
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 9,
                color: PdfColors.white,
              ),
              headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey700),
              cellStyle: const pw.TextStyle(fontSize: 8.5),
              headers: const ['Viên', 'X (mm)', 'Y (mm)', 'Điểm', 'Nguồn', 'Ghi chú'],
              data: [
                for (final s in a.shots)
                  [
                    '#${s.number}',
                    s.hole.xMm.toStringAsFixed(1),
                    s.hole.yMm.toStringAsFixed(1),
                    s.isInnerTen ? '${s.score} (X)' : '${s.score}',
                    s.hole.source == HoleSource.manual ? 'Thủ công' : 'Tự động',
                    [
                      if (s.isLineBreaker) 'Liếm vạch',
                      if (s.isNearBoundary) 'Sát biên',
                      if (s.hole.isSuspectedOverlap) 'Nghi chồng lỗ',
                      if (s.isMiss) 'Trượt',
                    ].join(', '),
                  ],
              ],
            ),
          ],
        ),
      );
    }

    return doc.save();
  }

  /// Ghi file PDF tạm và trả về [File].
  Future<File> exportPdfFile({
    required ShootingSession session,
    required List<ExportableRound> rounds,
  }) async {
    final dir = await _tempDirectoryProvider();
    final safeName = _sanitizeFileName(session.name);
    final file = File(
      '${dir.path}${Platform.pathSeparator}TargetScore_${safeName}_s${session.id}.pdf',
    );
    final bytes = await buildPdfBytes(session: session, rounds: rounds);
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Mở share sheet của thiết bị để chia sẻ file CSV hoặc PDF.
  Future<void> shareFile(File file, {required String subject}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: subject,
        text: subject,
      ),
    );
  }

  pw.Widget _buildSummaryBars(List<ExportableRound> rounds) {
    return pw.Column(
      children: [
        for (final r in rounds)
          () {
            final maxScore =
                r.analysis.maxPossibleScore > 0 ? r.analysis.maxPossibleScore : 1;
            final ratio = (r.analysis.totalScore / maxScore).clamp(0.0, 1.0);
            final moaStr = r.analysis.extremeSpreadMoa == null
                ? '—'
                : '${r.analysis.extremeSpreadMoa!.toStringAsFixed(2)} MOA';
            return pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 3),
              child: pw.Row(
                children: [
                  pw.SizedBox(
                    width: 65,
                    child: pw.Text(
                      'Lượt #${r.round.roundNumber}',
                      style: const pw.TextStyle(fontSize: 9),
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Container(
                      height: 12,
                      color: PdfColors.grey200,
                      child: pw.Align(
                        alignment: pw.Alignment.centerLeft,
                        child: pw.Container(
                          width: 260 * ratio,
                          height: 12,
                          color: PdfColors.green700,
                        ),
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 8),
                  pw.SizedBox(
                    width: 110,
                    child: pw.Text(
                      '${r.analysis.totalScore}/$maxScore ($moaStr)',
                      style: const pw.TextStyle(fontSize: 8.5),
                    ),
                  ),
                ],
              ),
            );
          }(),
      ],
    );
  }

  static String _fmtDate(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year} ${two(dt.hour)}:${two(dt.minute)}';
  }

  static String _sanitizeFileName(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    return cleaned.isEmpty ? 'baocao' : cleaned.substring(0, cleaned.length > 28 ? 28 : cleaned.length);
  }
}
