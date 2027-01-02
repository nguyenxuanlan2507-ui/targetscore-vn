import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:xml/xml.dart';

import '../../domain/entities/military_catalog.dart';
import '../../domain/entities/session_models.dart';
import '../../domain/scoring/score_evaluator.dart';
import 'report_export_service.dart';

typedef AssetBytesLoader = Future<Uint8List> Function(String assetPath);

/// Cấu hình ánh xạ cột của một mẫu Word `.docx` tổng hợp điểm theo loại súng/bài bắn.
class WordTemplateSpec {
  const WordTemplateSpec({
    required this.assetPath,
    required this.fileTag,
    required this.displayName,
    required this.targetColumnIndices,
    this.totalColumnIndex,
    this.ratingColumnIndex,
    required this.noteColumnIndex,
    this.isAllHitMiss = false,
    this.useStvBai2Rating = false,
  });

  final String assetPath;
  final String fileTag;
  final String displayName;

  /// Các chỉ số cột trong `TBL[1]` tương ứng với từng `slotIndex` của bài bắn.
  final List<int> targetColumnIndices;
  final int? totalColumnIndex;
  final int? ratingColumnIndex;
  final int noteColumnIndex;

  /// `true` nếu toàn bộ bia trong bảng là tính chạm (vd STV Bài 2, Bài 3, TRL Bài 1).
  final bool isAllHitMiss;

  /// Áp dụng quy tắc xếp loại ghi trực tiếp trong mẫu STV Bài 2
  /// (Giỏi: >=4 bia; Khá: 3 bia có 8c; Đạt: 2 bia; KĐ: <2 bia).
  final bool useStvBai2Rating;

  /// Chọn đúng biểu mẫu Word theo loại súng và bài bắn của buổi bắn.
  static WordTemplateSpec forSession(ShootingSession session) {
    final weapon = session.weapon;
    final rawCode = session.courseCode ?? '';
    final code = rawCode == 'tul1_bai_1' ? 'trl_bai_1' : rawCode;

    if (weapon == WeaponType.k54) {
      return const WordTemplateSpec(
        assetPath: MilitaryCourseCatalog.wordK54Bai1,
        fileTag: 'K54_Bai1',
        displayName: 'K54 bài 1.docx',
        targetColumnIndices: [4, 5, 6, 7], // Bia 4b | Bia 4c | Bia 4b | Bia 4c
        totalColumnIndex: 8, // +
        ratingColumnIndex: 9, // XL
        noteColumnIndex: 10, // GHI CHÚ
      );
    }

    if (weapon == WeaponType.trl) {
      return const WordTemplateSpec(
        assetPath: MilitaryCourseCatalog.wordTrlBai1,
        fileTag: 'TRL_Bai1',
        displayName: 'trl bài 1.docx',
        targetColumnIndices: [4, 5, 6], // Bia 16 | Bia 8 | Bia 8
        totalColumnIndex: 7, // +
        ratingColumnIndex: 8, // XL
        noteColumnIndex: 9, // GHI CHÚ
        isAllHitMiss: true,
      );
    }

    // STV-380 (hoặc fallback mặc định cho buổi bắn cũ).
    switch (code) {
      case 'bai_1':
        return const WordTemplateSpec(
          assetPath: MilitaryCourseCatalog.wordStvBai1,
          fileTag: 'STV380_Bai1',
          displayName: 'STV BÀI 1.docx',
          targetColumnIndices: [4, 5, 6], // Bia 4 | Bia 7 | Bia 8
          totalColumnIndex: 7, // +
          ratingColumnIndex: 8, // XL
          noteColumnIndex: 9, // GHI CHÚ
        );
      case 'bai_2':
        return const WordTemplateSpec(
          assetPath: MilitaryCourseCatalog.wordStvBai2,
          fileTag: 'STV380_Bai2',
          displayName: 'STV BÀI 2.docx',
          targetColumnIndices: [4, 5, 6, 7, 8], // Bia 5 | 6b | 7b | 10 | 8c
          totalColumnIndex: 9, // +
          ratingColumnIndex: 10, // XL
          noteColumnIndex: 11, // GHI CHÚ
          isAllHitMiss: true,
          useStvBai2Rating: true,
        );
      case 'bai_3':
        return const WordTemplateSpec(
          assetPath: MilitaryCourseCatalog.wordStvBai3,
          fileTag: 'STV380_Bai3',
          displayName: 'STV BÀI 3.docx',
          targetColumnIndices: [4, 5, 6, 7, 8], // Bia 5 | 6b | 7b | 7b2 | 8c
          totalColumnIndex: null, // Cột 9 là LĐ (Lựu đạn - để trống ghi tay)
          ratingColumnIndex: 10, // XL
          noteColumnIndex: 11, // GHI CHÚ
          isAllHitMiss: true,
        );
      case 'bai_0':
      default:
        return const WordTemplateSpec(
          assetPath: MilitaryCourseCatalog.wordStvBai0,
          fileTag: 'STV380_Bia4',
          displayName: 'STV BIA 4.docx',
          targetColumnIndices: [4], // Bia 4
          totalColumnIndex: 5, // Tổng điểm
          ratingColumnIndex: 6, // Xếp loại
          noteColumnIndex: 7, // GHI CHÚ
        );
    }
  }
}

/// Một dòng kết quả của 1 xạ thủ sẽ điền vào bảng điểm Word.
class WordScoreRow {
  const WordScoreRow({
    required this.fullName,
    required this.rank,
    required this.unit,
    required this.targetValues,
    required this.totalText,
    required this.ratingText,
    required this.noteText,
    this.grade,
  });

  final String fullName;
  final String rank;
  final String unit;

  /// Bản đồ `columnIndex -> text` cho các cột bia mục tiêu.
  final Map<int, String> targetValues;
  final String totalText;
  final String ratingText;
  final String noteText;
  final ScoreGrade? grade;
}

/// Dịch vụ xuất file Word (`.docx`) 100% OFFLINE dựa trên đúng các mẫu bảng điểm
/// của Trung đoàn 3 / Tiểu đoàn 9 (`STV BIA 4`, `STV BÀI 1/2/3`, `K54 bài 1`, `trl bài 1`).
///
/// Giữ nguyên toàn bộ định dạng gốc: quốc hiệu, tiêu ngữ, viền bảng, cột gộp,
/// đánh số thứ tự tự động, font Times New Roman và sơ đồ phương án bắn ở trang sau.
class WordExportService {
  WordExportService({
    AssetBytesLoader? loadAssetBytes,
    Future<Directory> Function()? outputDirectoryProvider,
  })  : _loadAssetBytes = loadAssetBytes ?? _defaultLoadAssetBytes,
        _outputDirectoryProvider =
            outputDirectoryProvider ?? _defaultOutputDirectory;

  final AssetBytesLoader _loadAssetBytes;
  final Future<Directory> Function() _outputDirectoryProvider;

  static Future<Uint8List> _defaultLoadAssetBytes(String assetPath) async {
    final bd = await rootBundle.load(assetPath);
    return bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes);
  }

  static Future<Directory> _defaultOutputDirectory() async {
    if (Platform.isWindows) {
      try {
        final docs = await getApplicationDocumentsDirectory();
        final outDir =
            Directory('${docs.path}${Platform.pathSeparator}TargetScoreVN_BaoCao');
        if (!outDir.existsSync()) {
          await outDir.create(recursive: true);
        }
        return outDir;
      } catch (_) {
        // Fallback nếu không đọc được Documents.
      }
    }
    return getTemporaryDirectory();
  }

  /// Gom nhóm các lượt bắn trong buổi thành danh sách dòng bảng điểm theo từng xạ thủ.
  List<WordScoreRow> buildRows({
    required ShootingSession session,
    required List<ExportableRound> rounds,
    required WordTemplateSpec spec,
  }) {
    // Gom nhóm theo shooterId (hoặc theo (tấm, loạt) cho các lượt chưa gán xạ thủ).
    final grouped = <String, List<ExportableRound>>{};
    final orderKeys = <String>[];

    for (final item in rounds) {
      final key = item.shooter != null
          ? 'shooter_${item.shooter!.id}'
          : 'anon_s${item.round.targetSheetNumber}_l${item.round.seriesNumber}';
      if (!grouped.containsKey(key)) {
        grouped[key] = [];
        orderKeys.add(key);
      }
      grouped[key]!.add(item);
    }

    final result = <WordScoreRow>[];
    for (final key in orderKeys) {
      final group = grouped[key]!;
      final shooter = group.first.shooter;

      // Chọn bản ghi đại diện cho mỗi vị trí cột bia.
      // Với bài K54 cơ bản (2 bia: 4b & 4c), nếu xạ thủ bắn 2 lượt liên tiếp
      // trên cùng buổi thì tự ánh xạ Lần 1 → cột 0,1 và Lần 2 → cột 2,3 của K54 bài 1.
      final bySlot = <int, ExportableRound>{};
      final isK54TwoSlot = session.weapon == WeaponType.k54 &&
          session.courseCode == 'k54_bia_4b_4c';
      if (isK54TwoSlot) {
        final perSlotList = <int, List<ExportableRound>>{};
        for (final item in group) {
          (perSlotList[item.round.targetSlotIndex] ??= []).add(item);
        }
        for (final entry in perSlotList.entries) {
          final list = entry.value
            ..sort((a, b) => a.round.roundNumber.compareTo(b.round.roundNumber));
          if (list.isNotEmpty && entry.key < 2) {
            bySlot[entry.key] = list[0];
          }
          if (list.length >= 2 && entry.key < 2) {
            bySlot[entry.key + 2] = list[1];
          }
        }
      } else {
        for (final item in group) {
          final idx = item.round.targetSlotIndex;
          final existing = bySlot[idx];
          if (existing == null) {
            bySlot[idx] = item;
          } else if (item.round.isVerified && !existing.round.isVerified) {
            bySlot[idx] = item;
          } else if (item.round.isVerified == existing.round.isVerified &&
              item.round.roundNumber >= existing.round.roundNumber) {
            bySlot[idx] = item;
          }
        }
      }

      final targetValues = <int, String>{};
      var totalRingScore = 0;
      var maxRingScore = 0;
      var ringShotsCount = 0;
      var ringTargetsCount = 0;
      var hitTargetsCount = 0;
      var hitMissSlotsCount = 0;
      var hasDraft = false;
      var hitBia8c = false;

      final sortedSlots = bySlot.keys.toList()..sort();
      for (final slotIdx in sortedSlots) {
        if (slotIdx < 0 || slotIdx >= spec.targetColumnIndices.length) {
          continue;
        }
        final colIdx = spec.targetColumnIndices[slotIdx];
        final item = bySlot[slotIdx]!;
        if (!item.round.isVerified) hasDraft = true;

        final hits = item.analysis.shots.where((s) => !s.isMiss).length;
        if (item.round.isHitMissMode) {
          hitMissSlotsCount++;
          final targetDestroyed = hits > 0;
          if (targetDestroyed) {
            hitTargetsCount++;
            final nameLower =
                (item.round.targetSlotName ?? '').toLowerCase();
            if (nameLower.contains('8c')) hitBia8c = true;
          }
          // Với bảng toàn bia chạm (STV Bài 2, Bài 3, TRL Bài 1): ghi 1 (trúng) / 0 (trượt).
          // Với bảng kết hợp (STV Bài 1): ghi số viên trúng dạng `x/3` hoặc `0`.
          targetValues[colIdx] = (spec.isAllHitMiss && ringTargetsCount == 0)
              ? (targetDestroyed ? '1' : '0')
              : (targetDestroyed ? '$hits/${item.round.declaredShots}' : '0');
        } else {
          ringTargetsCount++;
          totalRingScore += item.analysis.totalScore;
          maxRingScore += item.analysis.maxPossibleScore;
          ringShotsCount += item.round.declaredShots;
          targetValues[colIdx] = '${item.analysis.totalScore}';
        }
      }

      final hasRingSlot = ringTargetsCount > 0;

      // Tính ô Tổng (`+` hoặc `Tổng điểm`).
      String totalText = '';
      if (hasRingSlot && hitMissSlotsCount == 0) {
        totalText = '$totalRingScore';
      } else if (hasRingSlot && hitMissSlotsCount > 0) {
        totalText = '$totalRingScoređ/$hitTargetsCount bia';
      } else if (hitMissSlotsCount > 0) {
        totalText = '$hitTargetsCount';
      }

      // Đánh giá xếp loại (`XL` / `Xếp loại`) và tự động ghi `"Đạt"` vào cột
      // `GHI CHÚ` trong file Word cho các mức từ Đạt đến Giỏi!
      final courseEval = ScoreEvaluator.evaluateCourseRow(
        weapon: session.weapon,
        courseCode: session.courseCode,
        totalRingScore: totalRingScore,
        maxRingScore: maxRingScore,
        ringShotsCount: ringShotsCount,
        ringTargetsCount: ringTargetsCount,
        hitTargetsCount: hitTargetsCount,
        hitMissTargetsCount: hitMissSlotsCount,
        totalExpectedTargets: session.courseSlots.length,
        hitBia8c: hitBia8c,
      );

      final ratingText = courseEval?.ratingText ?? '';
      final noteParts = <String>[
        if (courseEval != null) courseEval.wordNoteText,
        if (hasDraft) '(nháp)',
      ];

      result.add(
        WordScoreRow(
          fullName: shooter?.fullName ??
              'Loạt #${group.first.round.seriesNumber} (chưa gán xạ thủ)',
          rank: shooter?.rank ?? '',
          unit: shooter?.unit ?? '',
          targetValues: targetValues,
          totalText: totalText,
          ratingText: ratingText,
          noteText: noteParts.join(' '),
          grade: courseEval?.grade,
        ),
      );
    }
    return result;
  }

  /// Tạo bytes của file `.docx` hoàn chỉnh từ đúng biểu mẫu Word theo loại súng/bài bắn.
  Future<Uint8List> buildDocxBytes({
    required ShootingSession session,
    required List<ExportableRound> rounds,
    DateTime? exportDate,
  }) async {
    final spec = WordTemplateSpec.forSession(session);
    final templateBytes = await _loadAssetBytes(spec.assetPath);
    final rows = buildRows(session: session, rounds: rounds, spec: spec);
    return _injectRowsIntoDocx(
      templateBytes: templateBytes,
      rows: rows,
      spec: spec,
      date: exportDate ?? DateTime.now(),
    );
  }

  /// Ghi file `.docx` ra thư mục đích (Windows: `Documents\TargetScoreVN_BaoCao\`;
  /// Android/iOS: thư mục tạm để chia sẻ) và trả về [File].
  Future<File> exportDocxFile({
    required ShootingSession session,
    required List<ExportableRound> rounds,
    DateTime? exportDate,
  }) async {
    final spec = WordTemplateSpec.forSession(session);
    final dir = await _outputDirectoryProvider();
    final now = exportDate ?? DateTime.now();
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}_'
        '${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}';
    final safeName = _sanitizeFileName(session.name);
    final file = File(
      '${dir.path}${Platform.pathSeparator}DanhSach_${spec.fileTag}_${safeName}_$stamp.docx',
    );
    final bytes = await buildDocxBytes(
      session: session,
      rounds: rounds,
      exportDate: now,
    );
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Mở Share Sheet trên Android/iOS để gửi file Word qua Zalo, Email, Drive...
  Future<void> shareDocx(File file, {required String subject}) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            file.path,
            mimeType:
                'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
          ),
        ],
        subject: subject,
        text: subject,
      ),
    );
  }

  Uint8List _injectRowsIntoDocx({
    required Uint8List templateBytes,
    required List<WordScoreRow> rows,
    required WordTemplateSpec spec,
    required DateTime date,
  }) {
    final archive = ZipDecoder().decodeBytes(templateBytes);
    final docEntry = archive.findFile('word/document.xml');
    if (docEntry == null) {
      throw StateError('Mẫu Word không hợp lệ: thiếu word/document.xml');
    }

    final xmlString = utf8.decode(docEntry.readBytes() ?? const <int>[]);
    final document = XmlDocument.parse(xmlString);
    final body = document.rootElement.childElements
        .firstWhere((e) => e.localName == 'body');
    final tables =
        body.childElements.where((e) => e.localName == 'tbl').toList();

    // 1. Điền ngày tháng năm vào TBL[0] (dòng 4, cột 2: "Đồng Nai, ngày ... tháng ... năm ...").
    if (tables.isNotEmpty) {
      _fillDateInHeaderTable(tables[0], date);
    }

    // 2. Điền dữ liệu xạ thủ & điểm số vào TBL[1] (bắt đầu từ hàng R2, giữ nguyên R0 & R1 tiêu đề).
    if (tables.length >= 2) {
      final scoreTable = tables[1];
      var trs =
          scoreTable.childElements.where((e) => e.localName == 'tr').toList();
      if (trs.length >= 3) {
        final templateDataRow = trs[2];
        // Nếu danh sách xạ thủ nhiều hơn số hàng trống có sẵn trong mẫu -> nhân bản hàng mẫu.
        while (trs.length - 2 < rows.length) {
          final cloned = templateDataRow.copy();
          scoreTable.children.add(cloned);
          trs.add(cloned);
        }

        for (var i = 0; i < rows.length; i++) {
          final tr = trs[i + 2];
          final cells =
              tr.childElements.where((e) => e.localName == 'tc').toList();
          final data = rows[i];

          // Cột 0: STT — mẫu gốc đã có đánh số tự động <w:numPr>, không ghi đè để tránh lặp "1 1".
          if (cells.isNotEmpty && !_cellHasAutoNumbering(cells[0])) {
            _setCellText(cells[0], '${i + 1}', align: 'center');
          }
          // Cột 1: HỌ VÀ TÊN
          if (cells.length > 1) {
            _setCellText(cells[1], data.fullName, align: 'left');
          }
          // Cột 2: CẤP BẬC
          if (cells.length > 2) {
            _setCellText(cells[2], data.rank, align: 'center');
          }
          // Cột 3: ĐƠN VỊ
          if (cells.length > 3) {
            _setCellText(cells[3], data.unit, align: 'center');
          }
          // Các cột bia mục tiêu
          for (final entry in data.targetValues.entries) {
            if (entry.key < cells.length) {
              _setCellText(cells[entry.key], entry.value, align: 'center');
            }
          }
          // Cột Tổng (`+` hoặc `Tổng điểm`)
          if (spec.totalColumnIndex != null &&
              spec.totalColumnIndex! < cells.length &&
              data.totalText.isNotEmpty) {
            _setCellText(
              cells[spec.totalColumnIndex!],
              data.totalText,
              align: 'center',
              bold: true,
            );
          }
          // Cột Xếp loại (`XL` hoặc `Xếp loại`)
          if (spec.ratingColumnIndex != null &&
              spec.ratingColumnIndex! < cells.length &&
              data.ratingText.isNotEmpty) {
            _setCellText(
              cells[spec.ratingColumnIndex!],
              data.ratingText,
              align: 'center',
              bold: true,
            );
          }
          // Cột GHI CHÚ
          if (spec.noteColumnIndex < cells.length &&
              data.noteText.isNotEmpty) {
            _setCellText(
              cells[spec.noteColumnIndex],
              data.noteText,
              align: 'left',
            );
          }
        }
      }
    }

    final updatedXmlBytes =
        Uint8List.fromList(utf8.encode(document.toXmlString()));

    final outArchive = Archive();
    for (final file in archive.files) {
      if (!file.isFile) continue;
      if (file.name == 'word/document.xml') {
        outArchive.addFile(
          ArchiveFile(file.name, updatedXmlBytes.length, updatedXmlBytes),
        );
      } else {
        final raw = file.readBytes() ?? Uint8List(0);
        outArchive.addFile(ArchiveFile(file.name, raw.length, raw));
      }
    }
    final encoded = ZipEncoder().encode(outArchive);
    return Uint8List.fromList(encoded);
  }

  void _fillDateInHeaderTable(XmlElement headerTable, DateTime date) {
    final rows =
        headerTable.childElements.where((e) => e.localName == 'tr').toList();
    if (rows.length < 4) return;
    final cells =
        rows[3].childElements.where((e) => e.localName == 'tc').toList();
    if (cells.length < 2) return;
    final dateCell = cells[1];
    final dd = date.day.toString().padLeft(2, '0');
    final mm = date.month.toString().padLeft(2, '0');
    final dateLine = 'Đồng Nai, ngày $dd tháng $mm năm ${date.year}';
    _setCellText(dateCell, dateLine, align: 'center', italic: true, fontSizeHalfPt: 26);
  }

  bool _cellHasAutoNumbering(XmlElement cell) {
    return cell.descendants
        .whereType<XmlElement>()
        .any((e) => e.localName == 'numPr');
  }

  void _setCellText(
    XmlElement cell,
    String text, {
    required String align,
    bool bold = false,
    bool italic = false,
    int fontSizeHalfPt = 24, // 12pt Times New Roman
  }) {
    final paragraphs =
        cell.childElements.where((e) => e.localName == 'p').toList();
    XmlElement p;
    if (paragraphs.isEmpty) {
      p = XmlElement(XmlName('w:p'));
      cell.children.add(p);
    } else {
      p = paragraphs.first;
      // Xoá các đoạn thừa (nếu có) và xoá run cũ trong đoạn đầu.
      for (final extra in paragraphs.skip(1)) {
        extra.remove();
      }
    }

    // Giữ lại pPr nhưng cập nhật căn lề cho đẹp mắt.
    var pPr = p.childElements.where((e) => e.localName == 'pPr').firstOrNull;
    if (pPr == null) {
      pPr = XmlElement(XmlName('w:pPr'));
      p.children.insert(0, pPr);
    }
    for (final jc in pPr.childElements.where((e) => e.localName == 'jc').toList()) {
      jc.remove();
    }
    pPr.children.add(
      XmlElement(XmlName('w:jc'), [XmlAttribute(XmlName('w:val'), align)]),
    );

    // Xoá các phần tử run/hyperlink/bookmark cũ, giữ lại pPr.
    for (final child in p.childElements.toList()) {
      if (child.localName != 'pPr') {
        child.remove();
      }
    }

    if (text.isEmpty) return;

    final rPrChildren = <XmlNode>[
      XmlElement(XmlName('w:rFonts'), [
        XmlAttribute(XmlName('w:ascii'), 'Times New Roman'),
        XmlAttribute(XmlName('w:hAnsi'), 'Times New Roman'),
        XmlAttribute(XmlName('w:cs'), 'Times New Roman'),
      ]),
      if (bold) XmlElement(XmlName('w:b')),
      if (italic) XmlElement(XmlName('w:i')),
      XmlElement(
        XmlName('w:sz'),
        [XmlAttribute(XmlName('w:val'), '$fontSizeHalfPt')],
      ),
      XmlElement(
        XmlName('w:szCs'),
        [XmlAttribute(XmlName('w:val'), '$fontSizeHalfPt')],
      ),
    ];

    final tAttrs = <XmlAttribute>[
      if (text.startsWith(' ') || text.endsWith(' '))
        XmlAttribute(XmlName('xml:space'), 'preserve'),
    ];

    final run = XmlElement(
      XmlName('w:r'),
      const [],
      [
        XmlElement(XmlName('w:rPr'), const [], rPrChildren),
        XmlElement(XmlName('w:t'), tAttrs, [XmlText(text)]),
      ],
    );
    p.children.add(run);
  }

  static String _sanitizeFileName(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    return cleaned.isEmpty
        ? 'baocao'
        : cleaned.substring(0, cleaned.length > 24 ? 24 : cleaned.length);
  }
}
