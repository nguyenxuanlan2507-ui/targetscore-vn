import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:targetscore_vn/core/geometry/point2d.dart';
import 'package:targetscore_vn/data/export/report_export_service.dart';
import 'package:targetscore_vn/data/export/word_export_service.dart';
import 'package:targetscore_vn/data/templates/target_template_json.dart';
import 'package:targetscore_vn/domain/entities/bullet_hole.dart';
import 'package:targetscore_vn/domain/entities/enums.dart';
import 'package:targetscore_vn/domain/entities/military_catalog.dart';
import 'package:targetscore_vn/domain/entities/session_models.dart';
import 'package:targetscore_vn/domain/scoring/round_analyzer.dart';
import 'package:xml/xml.dart';

void main() {
  final bia4Json =
      File('assets/templates/bia_so_4_reference.json').readAsStringSync();
  final bia4 = TargetTemplateJson.parse(bia4Json);
  final biaChamJson =
      File('assets/templates/bia_cham_reference.json').readAsStringSync();
  final biaCham = TargetTemplateJson.parse(biaChamJson);
  const analyzer = RoundAnalyzer();

  Future<Uint8List> loadLocalAsset(String path) async =>
      File(path).readAsBytes();

  List<List<String>> readScoreTableRows(Uint8List docxBytes) {
    final archive = ZipDecoder().decodeBytes(docxBytes);
    final docFile = archive.findFile('word/document.xml')!;
    final xml = XmlDocument.parse(utf8.decode(docFile.readBytes()!));
    final body =
        xml.rootElement.childElements.firstWhere((e) => e.localName == 'body');
    final tbl1 =
        body.childElements.where((e) => e.localName == 'tbl').elementAt(1);
    final rows = tbl1.childElements.where((e) => e.localName == 'tr').toList();
    return [
      for (final tr in rows)
        [
          for (final tc in tr.childElements.where((e) => e.localName == 'tc'))
            tc.descendants
                .whereType<XmlElement>()
                .where((e) => e.localName == 't')
                .map((e) => e.innerText)
                .join(),
        ],
    ];
  }

  String readDateCell(Uint8List docxBytes) {
    final archive = ZipDecoder().decodeBytes(docxBytes);
    final docFile = archive.findFile('word/document.xml')!;
    final xml = XmlDocument.parse(utf8.decode(docFile.readBytes()!));
    final body =
        xml.rootElement.childElements.firstWhere((e) => e.localName == 'body');
    final tbl0 =
        body.childElements.where((e) => e.localName == 'tbl').elementAt(0);
    final r3 =
        tbl0.childElements.where((e) => e.localName == 'tr').elementAt(3);
    final c1 = r3.childElements.where((e) => e.localName == 'tc').elementAt(1);
    return c1.descendants
        .whereType<XmlElement>()
        .where((e) => e.localName == 't')
        .map((e) => e.innerText)
        .join();
  }

  ShootingSession makeSession(WeaponType w, String courseCode) {
    final course = MilitaryCourseCatalog.findCourse(w, courseCode)!;
    return ShootingSession(
      id: 1,
      name: '${w.displayName} ${course.name}',
      distanceM: w.defaultDistanceM,
      templateId: bia4.id,
      templateJson: bia4Json,
      caliberName: w.caliberName,
      caliberMm: w.caliberMm,
      shotsPerRound: 3,
      rule: ScoringRule.inwardGauging,
      weaponCode: w.code,
      courseCode: course.code,
      courseSlotsJson: CourseTargetSlot.encodeList(course.slots),
      createdAt: DateTime(2026, 5, 19, 8, 30),
    );
  }

  ExportableRound makeRound({
    required int roundNumber,
    required int slotIndex,
    required String slotName,
    required TargetScoringMode mode,
    required Shooter shooter,
    required List<BulletHole> holes,
  }) {
    final template = mode == TargetScoringMode.ring5To10 ? bia4 : biaCham;
    final analysis = analyzer.analyze(
      template: template,
      holes: holes,
      caliberMm: 7.62,
      rule: ScoringRule.inwardGauging,
      distanceM: 100,
      declaredShots: 3,
    );
    return ExportableRound(
      round: ShotRound(
        id: roundNumber,
        sessionId: 1,
        shooterId: shooter.id,
        roundNumber: roundNumber,
        declaredShots: 3,
        status: RoundStatus.verified,
        seriesNumber: 1,
        targetSheetNumber: 1,
        targetSlotIndex: slotIndex,
        targetSlotName: slotName,
        scoringMode: mode,
        holes: holes,
        totalScore: analysis.totalScore,
        maxScore: analysis.maxPossibleScore,
        createdAt: DateTime(2026, 5, 19, 9, 0),
      ),
      analysis: analysis,
      shooter: shooter,
    );
  }

  group('WordExportService — xuất đúng 6 mẫu Word theo từng loại súng', () {
    final svc = WordExportService(loadAssetBytes: loadLocalAsset);
    const shooter = Shooter(
      id: 1,
      code: 'XT01',
      fullName: 'Nguyễn Văn Hùng',
      rank: 'Trung sĩ',
      unit: 'Đại đội 9',
    );
    const hitHoles3 = [
      BulletHole(id: '1', center: Point2D(0, 0)), // 10đ hoặc Trúng
      BulletHole(id: '2', center: Point2D(5, 0)), // 10đ hoặc Trúng
      BulletHole(id: '3', center: Point2D(60, 0)), // 9đ hoặc Trúng
    ];
    const missHoles = [
      BulletHole(id: 'm1', center: Point2D(240, 260)), // Trượt
    ];

    test('STV-380 Bài 0 (STV BIA 4.docx) điền đúng Họ tên, Cấp bậc, Đơn vị & điểm Bia 4',
        () async {
      final s = makeSession(WeaponType.stv380, 'bai_0');
      final bytes = await svc.buildDocxBytes(
        session: s,
        rounds: [
          makeRound(
            roundNumber: 1,
            slotIndex: 0,
            slotName: 'Bia số 4',
            mode: TargetScoringMode.ring5To10,
            shooter: shooter,
            holes: hitHoles3,
          ),
        ],
        exportDate: DateTime(2026, 5, 19),
      );

      expect(readDateCell(bytes), 'Đồng Nai, ngày 19 tháng 05 năm 2026');
      final rows = readScoreTableRows(bytes);
      // Cột 0 (STT) để trống text vì có sẵn auto-numbering <w:numPr>.
      expect(rows[2][0], '');
      expect(rows[2][1], 'Nguyễn Văn Hùng');
      expect(rows[2][2], 'Trung sĩ');
      expect(rows[2][3], 'Đại đội 9');
      expect(rows[2][4], '29'); // Bia 4
      expect(rows[2][5], '29'); // Tổng điểm
    });

    test('K54 Bài 1 (K54 bài 1.docx) điền đúng 4 cột Bia 4b, 4c, 4b, 4c & Tổng',
        () async {
      final s = makeSession(WeaponType.k54, 'k54_bai_1');
      final bytes = await svc.buildDocxBytes(
        session: s,
        rounds: [
          makeRound(
            roundNumber: 1,
            slotIndex: 0,
            slotName: 'Bia 4b (Lần 1)',
            mode: TargetScoringMode.ring5To10,
            shooter: shooter,
            holes: hitHoles3, // 29
          ),
          makeRound(
            roundNumber: 2,
            slotIndex: 1,
            slotName: 'Bia 4c (Lần 1)',
            mode: TargetScoringMode.ring5To10,
            shooter: shooter,
            holes: const [BulletHole(id: 'a', center: Point2D(0, 0))], // 10
          ),
          makeRound(
            roundNumber: 3,
            slotIndex: 2,
            slotName: 'Bia 4b (Lần 2)',
            mode: TargetScoringMode.ring5To10,
            shooter: shooter,
            holes: hitHoles3, // 29
          ),
          makeRound(
            roundNumber: 4,
            slotIndex: 3,
            slotName: 'Bia 4c (Lần 2)',
            mode: TargetScoringMode.ring5To10,
            shooter: shooter,
            holes: const [BulletHole(id: 'b', center: Point2D(0, 0))], // 10
          ),
        ],
        exportDate: DateTime(2026, 6, 1),
      );

      final rows = readScoreTableRows(bytes);
      expect(rows[2][1], 'Nguyễn Văn Hùng');
      expect(rows[2][2], 'Trung sĩ');
      expect(rows[2][3], 'Đại đội 9');
      expect(rows[2][4], '29'); // Bia 4b (1)
      expect(rows[2][5], '10'); // Bia 4c (1)
      expect(rows[2][6], '29'); // Bia 4b (2)
      expect(rows[2][7], '10'); // Bia 4c (2)
      expect(rows[2][8], '78'); // +
    });

    test('TRL Bài 1 (trl bài 1.docx) xuất đúng Bia 16, Bia 8, Bia 8 và không phình dung lượng',
        () async {
      final s = makeSession(WeaponType.trl, 'trl_bai_1');
      final bytes = await svc.buildDocxBytes(
        session: s,
        rounds: [
          makeRound(
            roundNumber: 1,
            slotIndex: 0,
            slotName: 'Bia số 16',
            mode: TargetScoringMode.hitMiss,
            shooter: shooter,
            holes: hitHoles3,
          ),
          makeRound(
            roundNumber: 2,
            slotIndex: 1,
            slotName: 'Bia số 8 (#1)',
            mode: TargetScoringMode.hitMiss,
            shooter: shooter,
            holes: hitHoles3,
          ),
          makeRound(
            roundNumber: 3,
            slotIndex: 2,
            slotName: 'Bia số 8 (#2)',
            mode: TargetScoringMode.hitMiss,
            shooter: shooter,
            holes: missHoles,
          ),
        ],
      );

      // File trl_bai_1.docx đã tối ưu < 150 KB thay vì 8.5 MB.
      expect(bytes.length, lessThan(150 * 1024));
      final rows = readScoreTableRows(bytes);
      expect(rows[2][1], 'Nguyễn Văn Hùng');
      expect(rows[2][4], '1'); // Bia 16 trúng
      expect(rows[2][5], '1'); // Bia 8 (#1) trúng
      expect(rows[2][6], '0'); // Bia 8 (#2) trượt
      expect(rows[2][7], '2'); // + = 2 mục tiêu trúng
    });

    test('STV-380 Bài 1, Bài 2 và Bài 3 đều tạo file Word hợp lệ đúng cột',
        () async {
      // STV Bài 1
      final s1 = makeSession(WeaponType.stv380, 'bai_1');
      final b1 = await svc.buildDocxBytes(
        session: s1,
        rounds: [
          makeRound(
            roundNumber: 1,
            slotIndex: 0,
            slotName: 'Bia số 4',
            mode: TargetScoringMode.ring5To10,
            shooter: shooter,
            holes: hitHoles3,
          ),
          makeRound(
            roundNumber: 2,
            slotIndex: 1,
            slotName: 'Bia số 7',
            mode: TargetScoringMode.hitMiss,
            shooter: shooter,
            holes: hitHoles3,
          ),
        ],
      );
      final r1 = readScoreTableRows(b1);
      expect(r1[2][4], '29'); // Bia 4
      expect(r1[2][5], '3/3'); // Bia 7

      // STV Bài 2: 4/5 mục tiêu trúng -> Xếp loại Giỏi
      final s2 = makeSession(WeaponType.stv380, 'bai_2');
      final b2 = await svc.buildDocxBytes(
        session: s2,
        rounds: [
          for (var i = 0; i < 4; i++)
            makeRound(
              roundNumber: i + 1,
              slotIndex: i,
              slotName: s2.courseSlots[i].displayName,
              mode: TargetScoringMode.hitMiss,
              shooter: shooter,
              holes: hitHoles3,
            ),
          makeRound(
            roundNumber: 5,
            slotIndex: 4,
            slotName: s2.courseSlots[4].displayName,
            mode: TargetScoringMode.hitMiss,
            shooter: shooter,
            holes: missHoles,
          ),
        ],
      );
      final r2 = readScoreTableRows(b2);
      expect(r2[2][4], '1');
      expect(r2[2][8], '0');
      expect(r2[2][9], '4'); // +
      expect(r2[2][10], 'Giỏi'); // XL theo đúng tiêu chuẩn trong mẫu STV BÀI 2

      // STV Bài 3: 5 bia + cột 9 LĐ giữ trống
      final s3 = makeSession(WeaponType.stv380, 'bai_3');
      final b3 = await svc.buildDocxBytes(
        session: s3,
        rounds: [
          makeRound(
            roundNumber: 1,
            slotIndex: 0,
            slotName: 'Bia số 5',
            mode: TargetScoringMode.hitMiss,
            shooter: shooter,
            holes: hitHoles3,
          ),
          makeRound(
            roundNumber: 2,
            slotIndex: 4,
            slotName: 'Bia số 8c',
            mode: TargetScoringMode.hitMiss,
            shooter: shooter,
            holes: hitHoles3,
          ),
        ],
      );
      final r3 = readScoreTableRows(b3);
      expect(r3[2][4], '1'); // Bia 5
      expect(r3[2][8], '1'); // Bia 8c
      expect(r3[2][9], ''); // LĐ để trống ghi tay
    });

    test('xuất vượt quá 75 xạ thủ tự động nhân bản hàng bảng không lỗi',
        () async {
      final s = makeSession(WeaponType.stv380, 'bai_0');
      final rounds = <ExportableRound>[];
      for (var i = 1; i <= 80; i++) {
        rounds.add(
          makeRound(
            roundNumber: i,
            slotIndex: 0,
            slotName: 'Bia số 4',
            mode: TargetScoringMode.ring5To10,
            shooter: Shooter(
              id: i,
              code: 'XT$i',
              fullName: 'Xạ thủ $i',
              rank: 'Binh nhất',
              unit: 'C9',
            ),
            holes: hitHoles3,
          ),
        );
      }
      final bytes = await svc.buildDocxBytes(session: s, rounds: rounds);
      final rows = readScoreTableRows(bytes);
      expect(rows.length, greaterThanOrEqualTo(82)); // 2 header + 80 data rows
      expect(rows[81][1], 'Xạ thủ 80');
      expect(rows[81][2], 'Binh nhất');
      expect(rows[81][4], '29');
    });

    test('K54 bắn cơ bản 2 bia (4b & 4c) 2 lượt liên tiếp tự điền đủ 4 cột trong K54 bài 1.docx',
        () async {
      final s = makeSession(WeaponType.k54, 'k54_bia_4b_4c');
      final bytes = await svc.buildDocxBytes(
        session: s,
        rounds: [
          makeRound(
            roundNumber: 1,
            slotIndex: 0,
            slotName: 'Bia số 4b',
            mode: TargetScoringMode.ring5To10,
            shooter: shooter,
            holes: hitHoles3, // 29
          ),
          makeRound(
            roundNumber: 2,
            slotIndex: 1,
            slotName: 'Bia số 4c',
            mode: TargetScoringMode.ring5To10,
            shooter: shooter,
            holes: const [BulletHole(id: 'a', center: Point2D(0, 0))], // 10
          ),
          makeRound(
            roundNumber: 3,
            slotIndex: 0,
            slotName: 'Bia số 4b',
            mode: TargetScoringMode.ring5To10,
            shooter: shooter,
            holes: const [BulletHole(id: 'b', center: Point2D(0, 0))], // 10
          ),
          makeRound(
            roundNumber: 4,
            slotIndex: 1,
            slotName: 'Bia số 4c',
            mode: TargetScoringMode.ring5To10,
            shooter: shooter,
            holes: hitHoles3, // 29
          ),
        ],
      );
      final rows = readScoreTableRows(bytes);
      expect(rows[2][4], '29'); // Bia 4b Lần 1
      expect(rows[2][5], '10'); // Bia 4c Lần 1
      expect(rows[2][6], '10'); // Bia 4b Lần 2
      expect(rows[2][7], '29'); // Bia 4c Lần 2
      expect(rows[2][8], '78'); // Tổng
    });
  });
}
