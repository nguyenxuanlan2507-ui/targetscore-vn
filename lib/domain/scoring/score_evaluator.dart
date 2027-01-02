import '../entities/enums.dart';
import '../entities/military_catalog.dart';
import 'round_analyzer.dart';

/// Mức xếp loại kết quả bắn theo quy ước huấn luyện đơn vị.
enum ScoreGrade {
  excellent(
    labelVi: 'Giỏi',
    shortLabel: 'Giỏi',
    isPassing: true,
    wordNote: 'Đạt',
  ),
  goodPlus(
    labelVi: 'Khá giỏi',
    shortLabel: 'Khá giỏi',
    isPassing: true,
    wordNote: 'Đạt',
  ),
  pass(
    labelVi: 'Đạt',
    shortLabel: 'Đạt',
    isPassing: true,
    wordNote: 'Đạt',
  ),
  fail(
    labelVi: 'Không đạt',
    shortLabel: 'KĐ',
    isPassing: false,
    wordNote: 'Không đạt',
  );

  const ScoreGrade({
    required this.labelVi,
    required this.shortLabel,
    required this.isPassing,
    required this.wordNote,
  });

  final String labelVi;
  final String shortLabel;

  /// `true` cho các mức từ Đạt đến Giỏi (ghi vào cột GHI CHÚ trong Word là `"Đạt"`).
  final bool isPassing;

  /// Chuỗi tự động điền vào cột **GHI CHÚ** trong danh sách Word (`.docx`).
  final String wordNote;
}

/// Phân bố số viên theo từng mức trên Bia số 4 (vòng 5–10 điểm).
class ShotGradeDistribution {
  const ShotGradeDistribution({
    required this.excellentCount,
    required this.goodPlusCount,
    required this.passCount,
    required this.failCount,
  });

  /// Viên đạt 9–10 điểm (Giỏi).
  final int excellentCount;

  /// Viên đạt 7–8 điểm (Khá giỏi).
  final int goodPlusCount;

  /// Viên đạt 5–6 điểm (Đạt).
  final int passCount;

  /// Viên < 5 điểm / trượt vòng 5 (Không đạt).
  final int failCount;

  int get total => excellentCount + goodPlusCount + passCount + failCount;
}

/// Kết quả phân tích & xếp loại chi tiết cho một lượt bắn (hiển thị trên UI).
class RoundEvaluation {
  const RoundEvaluation({
    required this.grade,
    required this.ruleDescription,
    required this.averagePerShot,
    required this.insights,
    this.distribution,
  });

  final ScoreGrade grade;
  final String ruleDescription;
  final double averagePerShot;
  final List<String> insights;
  final ShotGradeDistribution? distribution;
}

/// Kết quả xếp loại tổng hợp cho 1 xạ thủ trên toàn bài bắn (dùng cho tổng hợp
/// buổi bắn và xuất cột `XL` + `GHI CHÚ` trong file Word `.docx`).
class CourseEvaluation {
  const CourseEvaluation({
    required this.grade,
    required this.ruleDescription,
  });

  final ScoreGrade grade;
  final String ruleDescription;

  /// Chuỗi điền vào cột `XL` / `Xếp loại` trong Word.
  String get ratingText => grade.shortLabel;

  /// Chuỗi điền vào cột `GHI CHÚ` trong Word:
  /// từ **Đạt đến Giỏi** → `"Đạt"`, **Không đạt** → `"Không đạt"`.
  String get wordNoteText => grade.wordNote;
}

/// Bộ đánh giá xếp loại điểm và phân tích kỹ thuật bắn theo quy chuẩn đơn vị:
///  * Từng viên Bia số 4 (5–10đ): `5–6: Đạt`, `7–8: Khá giỏi`, `9–10: Giỏi`, `<5: Không đạt`.
///  * Bài 3 bia tính điểm (tối đa 90đ): `≤50: Không đạt`, `51–71: Đạt`, `72–80: Khá giỏi`, `81–90: Giỏi`.
///  * Từ **Đạt đến Giỏi** → tự động ghi **`Đạt`** vào cột `GHI CHÚ` trong file Word.
class ScoreEvaluator {
  const ScoreEvaluator._();

  /// Xếp loại 1 viên trên Bia số 4 (vòng 5–10 điểm).
  static ScoreGrade gradeSingleShot5To10(int score) {
    if (score >= 9) return ScoreGrade.excellent;
    if (score >= 7) return ScoreGrade.goodPlus;
    if (score >= 5) return ScoreGrade.pass;
    return ScoreGrade.fail;
  }

  /// Xếp loại tổng điểm 1 bia 3 viên tính điểm 5–10 (tối đa 30 điểm):
  ///  * `27–30đ` (TB 9–10đ/viên) → Giỏi
  ///  * `21–26đ` (TB 7–8.9đ/viên) → Khá giỏi
  ///  * `15–20đ` (TB 5–6.9đ/viên) → Đạt
  ///  * `≤ 14đ` → Không đạt
  static ScoreGrade gradeSingleTarget30(int totalScore) {
    if (totalScore >= 27) return ScoreGrade.excellent;
    if (totalScore >= 21) return ScoreGrade.goodPlus;
    if (totalScore >= 15) return ScoreGrade.pass;
    return ScoreGrade.fail;
  }

  /// Xếp loại tổng điểm bài 3 bia tính điểm (9 viên, tối đa 90 điểm):
  ///  * `≤ 50đ` → Không đạt
  ///  * `51–71đ` → Đạt
  ///  * `72–80đ` → Khá giỏi
  ///  * `81–90đ` (trên 80đ) → Giỏi
  static ScoreGrade gradeThreeTargets90(int totalScore) {
    if (totalScore <= 50) return ScoreGrade.fail;
    if (totalScore <= 71) return ScoreGrade.pass;
    if (totalScore <= 80) return ScoreGrade.goodPlus;
    return ScoreGrade.excellent;
  }

  /// Xếp loại tổng quát theo điểm trung bình/viên (áp dụng cho K54 4 bia 120đ,
  /// K54 2 bia 60đ hoặc số viên tuỳ biến).
  static ScoreGrade gradeByShotAverage({
    required int totalScore,
    required int totalShots,
  }) {
    if (totalShots <= 0) return ScoreGrade.fail;
    final avg = totalScore / totalShots;
    if (avg >= 9.0) return ScoreGrade.excellent;
    if (avg >= 7.0) return ScoreGrade.goodPlus;
    if (avg >= 5.0) return ScoreGrade.pass;
    return ScoreGrade.fail;
  }

  /// Phân tích & xếp loại chi tiết một lượt bắn đơn (hiển thị ở màn Duyệt kết quả).
  static RoundEvaluation evaluateRound({
    required RoundAnalysis analysis,
    required TargetScoringMode scoringMode,
  }) {
    final declared = analysis.countCheck.declared > 0
        ? analysis.countCheck.declared
        : (analysis.shots.isEmpty ? 1 : analysis.shots.length);
    final insights = <String>[];

    if (scoringMode == TargetScoringMode.hitMiss) {
      final hits = analysis.shots.where((s) => !s.isMiss).length;
      final ScoreGrade grade;
      if (hits <= 0) {
        grade = ScoreGrade.fail;
      } else if (hits >= declared) {
        grade = ScoreGrade.excellent;
      } else if (hits >= (declared * 0.66).ceil()) {
        grade = ScoreGrade.goodPlus;
      } else {
        grade = ScoreGrade.pass;
      }
      insights.add(
        hits > 0
            ? 'Tiêu diệt mục tiêu ($hits/$declared viên trúng) → Ghi chú Word: "${grade.wordNote}".'
            : 'Chưa trúng mục tiêu nào ($hits/$declared viên) → Ghi chú Word: "Không đạt".',
      );
      _appendBallisticsInsights(analysis, insights);
      return RoundEvaluation(
        grade: grade,
        ruleDescription: 'Bia tính chạm: 1+ viên trúng = Đạt, ≥2/3 = Khá giỏi, trúng đủ = Giỏi',
        averagePerShot: hits / declared,
        insights: insights,
      );
    }

    // Chế độ tính điểm vòng 5–10.
    var exc = 0;
    var good = 0;
    var pass = 0;
    var fail = 0;
    for (final s in analysis.shots) {
      switch (gradeSingleShot5To10(s.score)) {
        case ScoreGrade.excellent:
          exc++;
        case ScoreGrade.goodPlus:
          good++;
        case ScoreGrade.pass:
          pass++;
        case ScoreGrade.fail:
          fail++;
      }
    }
    // Viên khai báo chưa trúng/thiếu tính vào nhóm Không đạt.
    if (analysis.shots.length < declared) {
      fail += declared - analysis.shots.length;
    }

    final ScoreGrade grade;
    final String ruleDesc;
    if (analysis.maxPossibleScore == 90) {
      grade = gradeThreeTargets90(analysis.totalScore);
      ruleDesc = 'Thang 3 bia (90đ): ≤50 KĐ • 51–71 Đạt • 72–80 Khá giỏi • 81–90 Giỏi';
    } else if (analysis.maxPossibleScore == 30) {
      grade = gradeSingleTarget30(analysis.totalScore);
      ruleDesc = 'Thang Bia 4 (5–10đ/viên): 15–20 Đạt • 21–26 Khá giỏi • 27–30 Giỏi';
    } else {
      grade = gradeByShotAverage(
        totalScore: analysis.totalScore,
        totalShots: declared,
      );
      ruleDesc = 'Thang TB/viên: 5–6 Đạt • 7–8 Khá giỏi • 9–10 Giỏi';
    }

    final avg = analysis.totalScore / declared;
    insights.add(
      'Trung bình ${avg.toStringAsFixed(1)} điểm/viên (${analysis.totalScore}/${analysis.maxPossibleScore}đ) '
      '→ Xếp loại: ${grade.labelVi} (Ghi chú Word: "${grade.wordNote}").',
    );
    _appendBallisticsInsights(analysis, insights);

    return RoundEvaluation(
      grade: grade,
      ruleDescription: ruleDesc,
      averagePerShot: avg,
      insights: insights,
      distribution: ShotGradeDistribution(
        excellentCount: exc,
        goodPlusCount: good,
        passCount: pass,
        failCount: fail,
      ),
    );
  }

  /// Đánh giá xếp loại tổng hợp của 1 xạ thủ trên toàn bài bắn (dùng cho bảng
  /// tổng hợp buổi bắn và điền tự động `XL` + `GHI CHÚ` trong file Word `.docx`).
  static CourseEvaluation? evaluateCourseRow({
    required WeaponType? weapon,
    required String? courseCode,
    required int totalRingScore,
    required int maxRingScore,
    required int ringShotsCount,
    required int ringTargetsCount,
    required int hitTargetsCount,
    required int hitMissTargetsCount,
    required int totalExpectedTargets,
    bool hitBia8c = false,
  }) {
    final normalizedCode = courseCode == 'tul1_bai_1' ? 'trl_bai_1' : (courseCode ?? '');

    // 1. Bài hoàn toàn tính điểm vòng 5–10.
    if (ringTargetsCount > 0 && hitMissTargetsCount == 0) {
      // Bài 3 bia tính điểm (3 × 30 = 90 điểm) → áp dụng chính xác thang 90đ.
      if (maxRingScore == 90 || ringTargetsCount == 3) {
        return CourseEvaluation(
          grade: gradeThreeTargets90(totalRingScore),
          ruleDescription: '≤50 KĐ • 51–71 Đạt • 72–80 Khá giỏi • 81–90 Giỏi',
        );
      }
      // Bài 1 bia tính điểm (Bài 0 Bia số 4: 30đ).
      if (maxRingScore == 30 || ringTargetsCount == 1) {
        return CourseEvaluation(
          grade: gradeSingleTarget30(totalRingScore),
          ruleDescription: '15–20 Đạt • 21–26 Khá giỏi • 27–30 Giỏi',
        );
      }
      // K54 (2 hoặc 4 bia: 60đ hoặc 120đ) hoặc tuỳ biến nhiều bia tính điểm.
      return CourseEvaluation(
        grade: gradeByShotAverage(
          totalScore: totalRingScore,
          totalShots: ringShotsCount > 0 ? ringShotsCount : (maxRingScore ~/ 10),
        ),
        ruleDescription: 'TB/viên: 5–6 Đạt • 7–8 Khá giỏi • 9–10 Giỏi',
      );
    }

    // 2. Bài kết hợp (vd STV Bài 1: Bia 4 tính điểm 5–10 + Bia 7, Bia 8 tính chạm).
    if (ringTargetsCount > 0 && hitMissTargetsCount > 0) {
      final bia4Grade = gradeSingleTarget30(totalRingScore);
      final ScoreGrade grade;
      if (bia4Grade == ScoreGrade.excellent &&
          hitTargetsCount >= hitMissTargetsCount) {
        grade = ScoreGrade.excellent;
      } else if (totalRingScore >= 21 && hitTargetsCount >= 1) {
        grade = ScoreGrade.goodPlus;
      } else if (totalRingScore >= 15 ||
          (totalRingScore >= 10 && hitTargetsCount >= 1) ||
          hitTargetsCount >= 2) {
        grade = ScoreGrade.pass;
      } else {
        grade = ScoreGrade.fail;
      }
      return CourseEvaluation(
        grade: grade,
        ruleDescription: 'Kết hợp Bia 4 (5–10đ) + $hitMissTargetsCount bia chạm',
      );
    }

    // 3. Bài hoàn toàn tính điểm chạm.
    if (hitMissTargetsCount == 0) return null;

    if (weapon == WeaponType.stv380 && normalizedCode == 'bai_2') {
      final ScoreGrade grade;
      if (hitTargetsCount >= 4) {
        grade = ScoreGrade.excellent;
      } else if (hitTargetsCount == 3 && hitBia8c) {
        grade = ScoreGrade.goodPlus;
      } else if (hitTargetsCount >= 2) {
        grade = ScoreGrade.pass;
      } else {
        grade = ScoreGrade.fail;
      }
      return CourseEvaluation(
        grade: grade,
        ruleDescription: 'STV Bài 2: ≥4 bia Giỏi • 3 bia (có 8c) Khá giỏi • 2 bia Đạt',
      );
    }

    if (weapon == WeaponType.stv380 && normalizedCode == 'bai_3') {
      final ScoreGrade grade;
      if (hitTargetsCount >= 5) {
        grade = ScoreGrade.excellent;
      } else if (hitTargetsCount == 4) {
        grade = ScoreGrade.goodPlus;
      } else if (hitTargetsCount == 3) {
        grade = ScoreGrade.pass;
      } else {
        grade = ScoreGrade.fail;
      }
      return CourseEvaluation(
        grade: grade,
        ruleDescription: 'STV Bài 3 (5 bia chạm): 5 Giỏi • 4 Khá giỏi • 3 Đạt',
      );
    }

    // TRL Bài 1 (3 mục tiêu chạm) hoặc bài chạm tuỳ biến khác.
    final expected =
        totalExpectedTargets > 0 ? totalExpectedTargets : hitMissTargetsCount;
    final ScoreGrade grade;
    if (hitTargetsCount <= 0) {
      grade = ScoreGrade.fail;
    } else if (hitTargetsCount >= expected) {
      grade = ScoreGrade.excellent;
    } else if (hitTargetsCount >= (expected * 0.66).ceil()) {
      grade = ScoreGrade.goodPlus;
    } else {
      grade = ScoreGrade.pass;
    }
    return CourseEvaluation(
      grade: grade,
      ruleDescription: 'Tính chạm $hitTargetsCount/$expected mục tiêu',
    );
  }

  static void _appendBallisticsInsights(
    RoundAnalysis analysis,
    List<String> insights,
  ) {
    final g = analysis.group;
    final off = analysis.mpiOffset;
    if (g == null || off == null) return;

    // 1. Nhận xét độ lệch tâm chạm (MPI).
    if (off.radialMm <= 20.0) {
      insights.add(
        'Tâm chạm trung bình (MPI) rất sát hồng tâm (lệch ${(off.radialMm / 10).toStringAsFixed(1)} cm).',
      );
    } else {
      final dirs = <String>[];
      if (off.horizontalAbsMm >= 10) {
        dirs.add(
          off.horizontalDirection == HorizontalDirection.right
              ? 'chỉnh đường ngắm sang Trái ${(off.horizontalAbsMm / 10).toStringAsFixed(1)} cm'
              : 'chỉnh đường ngắm sang Phải ${(off.horizontalAbsMm / 10).toStringAsFixed(1)} cm',
        );
      }
      if (off.verticalAbsMm >= 10) {
        dirs.add(
          off.verticalDirection == VerticalDirection.high
              ? 'hạ điểm ngắm xuống ${(off.verticalAbsMm / 10).toStringAsFixed(1)} cm'
              : 'nâng điểm ngắm lên ${(off.verticalAbsMm / 10).toStringAsFixed(1)} cm',
        );
      }
      if (dirs.isNotEmpty) {
        insights.add('Tâm chạm lệch — gợi ý ${dirs.join(' và ')}.');
      }
    }

    // 2. Nhận xét độ chụm & so sánh tản ngang / tản dọc (khi có >= 2 viên).
    if (g.shotCount >= 2) {
      final esCm = g.extremeSpreadMm / 10.0;
      if (esCm <= 5.0) {
        insights.add('Độ chụm nhóm bắn tốt (ES ${esCm.toStringAsFixed(1)} cm).');
      } else if (esCm <= 12.0) {
        insights.add('Độ chụm mức khá (ES ${esCm.toStringAsFixed(1)} cm).');
      } else {
        insights.add(
          'Nhóm bắn còn tản rộng (ES ${esCm.toStringAsFixed(1)} cm) — cần ổn định tư thế & điểm tỳ.',
        );
      }

      if (g.horizontalSpreadMm > 15 &&
          g.horizontalSpreadMm > g.verticalSpreadMm * 1.5) {
        insights.add(
          'Độ tản ngang (${(g.horizontalSpreadMm / 10).toStringAsFixed(1)} cm) lớn hơn tản dọc '
          '— lưu ý kiểm soát lực kéo cò đều tay và tránh nghiêng súng.',
        );
      } else if (g.verticalSpreadMm > 15 &&
          g.verticalSpreadMm > g.horizontalSpreadMm * 1.5) {
        insights.add(
          'Độ tản dọc (${(g.verticalSpreadMm / 10).toStringAsFixed(1)} cm) lớn hơn tản ngang '
          '— lưu ý ổn định nhịp thở và độ cao đầu ruồi khi bóp cò.',
        );
      }
    }
  }
}
