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
import 'package:targetscore_vn/domain/scoring/score_evaluator.dart';
import 'package:xml/xml.dart';

void main() {
  group('ScoreEvaluator — thang đánh giá Bia 4 (5–10đ) & 3 bia (90đ)', () {
    test('Từng viên Bia số 4 (5–10đ): 5-6 Đạt, 7-8 Khá giỏi, 9-10 Giỏi, <5 KĐ',
        () {
      expect(ScoreEvaluator.gradeSingleShot5To10(0), ScoreGrade.fail);
      expect(ScoreEvaluator.gradeSingleShot5To10(4), ScoreGrade.fail);
      expect(ScoreEvaluator.gradeSingleShot5To10(5), ScoreGrade.pass);
      expect(ScoreEvaluator.gradeSingleShot5To10(6), ScoreGrade.pass);
      expect(ScoreEvaluator.gradeSingleShot5To10(7), ScoreGrade.goodPlus);
      expect(ScoreEvaluator.gradeSingleShot5To10(8), ScoreGrade.goodPlus);
      expect(ScoreEvaluator.gradeSingleShot5To10(9), ScoreGrade.excellent);
      expect(ScoreEvaluator.gradeSingleShot5To10(10), ScoreGrade.excellent);
    });

    test('Bài 3 bia tính điểm (90đ): <=50 KĐ, 51-71 Đạt, 72-80 Khá giỏi, 81-90 Giỏi',
        () {
      expect(ScoreEvaluator.gradeThreeTargets90(0), ScoreGrade.fail);
      expect(ScoreEvaluator.gradeThreeTargets90(50), ScoreGrade.fail);
      expect(ScoreEvaluator.gradeThreeTargets90(51), ScoreGrade.pass);
      expect(ScoreEvaluator.gradeThreeTargets90(71), ScoreGrade.pass);
      expect(ScoreEvaluator.gradeThreeTargets90(72), ScoreGrade.goodPlus);
      expect(ScoreEvaluator.gradeThreeTargets90(80), ScoreGrade.goodPlus);
      expect(ScoreEvaluator.gradeThreeTargets90(81), ScoreGrade.excellent);
      expect(ScoreEvaluator.gradeThreeTargets90(90), ScoreGrade.excellent);

      // Quy tắc Ghi chú Word: từ Đạt đến Giỏi -> "Đạt"; Không đạt -> "Không đạt".
      expect(ScoreGrade.fail.wordNote, 'Không đạt');
      expect(ScoreGrade.pass.wordNote, 'Đạt');
      expect(ScoreGrade.goodPlus.wordNote, 'Đạt');
      expect(ScoreGrade.excellent.wordNote, 'Đạt');
    });

    test('Bia số 4 3 viên (30đ): phân tích đủ phân bố viên & gợi ý kỹ thuật',
        () {
      final bia4 = TargetTemplateJson.parse(
        File('assets/templates/bia_so_4_reference.json').readAsStringSync(),
      );
      const analyzer = RoundAnalyzer();
      final analysis = analyzer.analyze(
        template: bia4,
        holes: const [
          BulletHole(id: '1', center: Point2D(10, 0)), // 10đ (Giỏi)
          BulletHole(id: '2', center: Point2D(120, 0)), // 8đ (Khá giỏi)
          BulletHole(id: '3', center: Point2D(220, 0)), // 6đ (Đạt)
        ],
        caliberMm: 7.62,
        rule: ScoringRule.centerOnly,
        distanceM: 100,
        declaredShots: 3,
      );
      final eval = ScoreEvaluator.evaluateRound(
        analysis: analysis,
        scoringMode: TargetScoringMode.ring5To10,
      );
      expect(analysis.totalScore, 24);
      expect(eval.grade, ScoreGrade.goodPlus); // 24/30 -> Khá giỏi
      expect(eval.grade.wordNote, 'Đạt');
      expect(eval.distribution!.excellentCount, 1);
      expect(eval.distribution!.goodPlusCount, 1);
      expect(eval.distribution!.passCount, 1);
      expect(eval.distribution!.failCount, 0);
      expect(eval.insights, isNotEmpty);
    });

    test('Xuất file Word ghi đúng Xếp loại và ghi "Đạt" vào cột GHI CHÚ cho Đạt→Giỏi',
        () async {
      final bia4Json =
          File('assets/templates/bia_so_4_reference.json').readAsStringSync();
      final bia4 = TargetTemplateJson.parse(bia4Json);
      const analyzer = RoundAnalyzer();
      final wordSvc = WordExportService(
        loadAssetBytes: (p) async => Uint8List.fromList(File(p).readAsBytesSync()),
      );

      // Tạo bài 3 bia tính điểm (90đ) với 4 xạ thủ ở đúng 4 ngưỡng điểm:
      //  - Xạ thủ 1: 45đ (<=50) -> XL: KĐ, GHI CHÚ: Không đạt
      //  - Xạ thủ 2: 60đ (51-71) -> XL: Đạt, GHI CHÚ: Đạt
      //  - Xạ thủ 3: 78đ (72-80) -> XL: Khá giỏi, GHI CHÚ: Đạt
      //  - Xạ thủ 4: 87đ (81-90) -> XL: Giỏi, GHI CHÚ: Đạt
      const slots3 = [
        CourseTargetSlot(
          slotIndex: 0,
          targetCode: 'bia_4',
          displayName: 'Bia số 4',
          scoringMode: TargetScoringMode.ring5To10,
          templateId: MilitaryCourseCatalog.templateBia4Id,
        ),
        CourseTargetSlot(
          slotIndex: 1,
          targetCode: 'bia_7',
          displayName: 'Bia số 7',
          scoringMode: TargetScoringMode.ring5To10,
          templateId: MilitaryCourseCatalog.templateBia4Id,
        ),
        CourseTargetSlot(
          slotIndex: 2,
          targetCode: 'bia_8',
          displayName: 'Bia số 8',
          scoringMode: TargetScoringMode.ring5To10,
          templateId: MilitaryCourseCatalog.templateBia4Id,
        ),
      ];
      final session = ShootingSession(
        id: 1,
        name: 'STV-380 Bài 3 (3 bia tính điểm)',
        distanceM: 100,
        templateId: bia4.id,
        templateJson: bia4Json,
        caliberName: '7.62 mm',
        caliberMm: 7.62,
        shotsPerRound: 3,
        rule: ScoringRule.centerOnly,
        weaponCode: WeaponType.stv380.code,
        courseCode: 'bai_1', // mẫu 3 bia STV BÀI 1 (cột 4,5,6 = 3 bia, 7=+, 8=XL, 9=GHI CHÚ)
        courseSlotsJson: CourseTargetSlot.encodeList(slots3),
        createdAt: DateTime(2027, 1, 2),
      );

      // Helper tạo 3 viên đạt điểm mục tiêu bằng toạ độ bán kính trên bia_so_4_reference.
      Point2D ptForScore(int sc) {
        switch (sc) {
          case 10:
            return const Point2D(10, 0);
          case 9:
            return const Point2D(70, 0);
          case 8:
            return const Point2D(120, 0);
          case 7:
            return const Point2D(170, 0);
          case 6:
            return const Point2D(220, 0);
          case 5:
            return const Point2D(270, 0);
          default:
            return const Point2D(320, 0);
        }
      }

      List<ExportableRound> makeShooterRounds(
        Shooter sh,
        List<List<int>> perTargetScores,
        int baseRoundId,
      ) {
        return [
          for (var sIdx = 0; sIdx < 3; sIdx++)
            () {
              final holes = [
                for (var k = 0; k < 3; k++)
                  BulletHole(
                    id: '${sh.id}_${sIdx}_$k',
                    center: ptForScore(perTargetScores[sIdx][k]),
                  ),
              ];
              final a = analyzer.analyze(
                template: bia4,
                holes: holes,
                caliberMm: 7.62,
                rule: ScoringRule.centerOnly,
                distanceM: 100,
                declaredShots: 3,
              );
              return ExportableRound(
                round: ShotRound(
                  id: baseRoundId + sIdx,
                  sessionId: 1,
                  shooterId: sh.id,
                  roundNumber: baseRoundId + sIdx,
                  declaredShots: 3,
                  status: RoundStatus.verified,
                  seriesNumber: 1,
                  targetSheetNumber: 1,
                  targetSlotIndex: sIdx,
                  targetSlotName: slots3[sIdx].displayName,
                  scoringMode: TargetScoringMode.ring5To10,
                  holes: holes,
                  totalScore: a.totalScore,
                  maxScore: a.maxPossibleScore,
                  createdAt: DateTime(2027, 1, 2),
                ),
                analysis: a,
                shooter: sh,
              );
            }(),
        ];
      }

      final rounds = <ExportableRound>[
        // 45đ (15+15+15) -> Không đạt
        ...makeShooterRounds(
          const Shooter(id: 1, code: 'S1', fullName: 'Xạ thủ KĐ', rank: 'Binh nhất', unit: 'C9'),
          const [[5, 5, 5], [5, 5, 5], [5, 5, 5]],
          1,
        ),
        // 60đ (20+20+20) -> Đạt
        ...makeShooterRounds(
          const Shooter(id: 2, code: 'S2', fullName: 'Xạ thủ Đạt', rank: 'Hạ sĩ', unit: 'C9'),
          const [[7, 7, 6], [7, 7, 6], [7, 7, 6]],
          10,
        ),
        // 78đ (26+26+26) -> Khá giỏi
        ...makeShooterRounds(
          const Shooter(id: 3, code: 'S3', fullName: 'Xạ thủ Khá giỏi', rank: 'Trung sĩ', unit: 'C9'),
          const [[9, 9, 8], [9, 9, 8], [9, 9, 8]],
          20,
        ),
        // 87đ (29+29+29) -> Giỏi
        ...makeShooterRounds(
          const Shooter(id: 4, code: 'S4', fullName: 'Xạ thủ Giỏi', rank: 'Thượng sĩ', unit: 'C9'),
          const [[10, 10, 9], [10, 10, 9], [10, 10, 9]],
          30,
        ),
      ];

      final bytes = await wordSvc.buildDocxBytes(session: session, rounds: rounds);
      final archive = ZipDecoder().decodeBytes(bytes);
      final xml = XmlDocument.parse(
        utf8.decode(archive.findFile('word/document.xml')!.readBytes()!),
      );
      final body =
          xml.rootElement.childElements.firstWhere((e) => e.localName == 'body');
      final tbl1 =
          body.childElements.where((e) => e.localName == 'tbl').elementAt(1);
      final rows = tbl1.childElements.where((e) => e.localName == 'tr').toList();

      List<String> rowTexts(int rIdx) => [
            for (final tc in rows[rIdx].childElements.where((e) => e.localName == 'tc'))
              tc.descendants
                  .whereType<XmlElement>()
                  .where((e) => e.localName == 't')
                  .map((e) => e.innerText)
                  .join(),
          ];

      // R2: 45đ -> XL='KĐ', GHI CHÚ='Không đạt'
      expect(rowTexts(2)[7], '45');
      expect(rowTexts(2)[8], 'KĐ');
      expect(rowTexts(2)[9], 'Không đạt');

      // R3: 60đ -> XL='Đạt', GHI CHÚ='Đạt'
      expect(rowTexts(3)[7], '60');
      expect(rowTexts(3)[8], 'Đạt');
      expect(rowTexts(3)[9], 'Đạt');

      // R4: 78đ -> XL='Khá giỏi', GHI CHÚ='Đạt'
      expect(rowTexts(4)[7], '78');
      expect(rowTexts(4)[8], 'Khá giỏi');
      expect(rowTexts(4)[9], 'Đạt');

      // R5: 87đ -> XL='Giỏi', GHI CHÚ='Đạt'
      expect(rowTexts(5)[7], '87');
      expect(rowTexts(5)[8], 'Giỏi');
      expect(rowTexts(5)[9], 'Đạt');
    });
  });
}
