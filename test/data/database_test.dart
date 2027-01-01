import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:targetscore_vn/core/error/app_failure.dart';
import 'package:targetscore_vn/core/geometry/point2d.dart';
import 'package:targetscore_vn/data/db/app_database.dart';
import 'package:targetscore_vn/data/repositories/default_template_repository.dart';
import 'package:targetscore_vn/data/repositories/drift_round_repository.dart';
import 'package:targetscore_vn/data/repositories/drift_session_repository.dart';
import 'package:targetscore_vn/data/repositories/drift_shooter_repository.dart';
import 'package:targetscore_vn/data/templates/target_template_json.dart';
import 'package:targetscore_vn/domain/entities/bullet_hole.dart';
import 'package:targetscore_vn/domain/entities/caliber_preset.dart';
import 'package:targetscore_vn/domain/entities/enums.dart';
import 'package:targetscore_vn/domain/entities/session_models.dart';

void main() {
  late AppDatabase db;
  late DriftShooterRepository shooters;
  late DriftSessionRepository sessions;
  late DriftRoundRepository rounds;
  late DefaultTemplateRepository templates;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    shooters = DriftShooterRepository(db);
    sessions = DriftSessionRepository(db);
    rounds = DriftRoundRepository(db);
    templates = DefaultTemplateRepository(
      database: db,
      loadAsset: (path) async => File(path).readAsString(),
    );
  });

  tearDown(() => db.close());

  Future<int> newSession() async {
    final t = (await templates.findById('concentric_default'))!;
    return sessions.create(
      name: 'Buổi bắn thử',
      distanceM: 100,
      template: t,
      templateJson: TargetTemplateJson.encode(t),
      caliber: const CaliberPreset(id: '5_56', name: '5.56 mm', diameterMm: 5.56),
      shotsPerRound: 5,
      rule: ScoringRule.inwardGauging,
      weatherNote: 'Nắng, gió nhẹ',
      clickUnit: ClickUnit.mil,
      clickValue: 0.1,
    );
  }

  group('Xạ thủ', () {
    test('thêm, sửa, xoá, cấp bậc, trùng mã', () async {
      final id = await shooters.add(
        code: 'XT01',
        fullName: 'Nguyễn Văn A',
        rank: 'Trung sĩ',
        unit: 'Đại đội 9',
      );
      final s = (await shooters.getById(id))!;
      expect(s.fullName, 'Nguyễn Văn A');
      expect(s.rank, 'Trung sĩ');
      expect(s.unit, 'Đại đội 9');

      await expectLater(
        shooters.add(code: 'XT01', fullName: 'Trần B'),
        throwsA(isA<StorageFailure>()
            .having((e) => e.message, 'message', contains('đã tồn tại'))),
      );

      await expectLater(
          shooters.add(code: ' ', fullName: 'X'), throwsA(isA<StorageFailure>()));

      await shooters.update(Shooter(
        id: s.id,
        code: s.code,
        fullName: 'Nguyễn Văn An',
        rank: 'Thượng sĩ',
        unit: s.unit,
      ));
      final updated = (await shooters.getById(id))!;
      expect(updated.fullName, 'Nguyễn Văn An');
      expect(updated.rank, 'Thượng sĩ');

      expect((await shooters.watchAll().first), hasLength(1));
      await shooters.delete(id);
      expect(await shooters.getById(id), isNull);
    });
  });

  group('Mẫu bia', () {
    test('nạp mẫu dựng sẵn và lưu / xoá mẫu tuỳ chỉnh', () async {
      final builtIn = await templates.loadAll();
      expect(builtIn.map((t) => t.id),
          containsAll(['concentric_default', 'polygon_reference']));

      final custom = File('assets/templates/polygon_reference.json')
          .readAsStringSync()
          .replaceFirst('"polygon_reference"', '"bia_so_4_cua_toi"');
      await templates.saveCustomFromJson(custom);
      expect((await templates.loadAll()).map((t) => t.id), contains('bia_so_4_cua_toi'));

      await templates.deleteCustom('bia_so_4_cua_toi');
      expect(await templates.findById('bia_so_4_cua_toi'), isNull);
    });

    test('không cho ghi đè mã mẫu dựng sẵn', () async {
      final json = File('assets/templates/concentric_default.json').readAsStringSync();
      await expectLater(
          templates.saveCustomFromJson(json), throwsA(isA<TemplateFormatException>()));
    });

    test('JSON sai không được lưu', () async {
      await expectLater(templates.saveCustomFromJson('{}'),
          throwsA(isA<TemplateFormatException>()));
      expect(await db.select(db.customTemplates).get(), isEmpty);
    });
  });

  group('Buổi bắn & lượt bắn', () {
    test('tạo buổi bắn và đọc lại cấu hình', () async {
      final id = await newSession();
      final s = (await sessions.getById(id))!;
      expect(s.name, 'Buổi bắn thử');
      expect(s.distanceM, 100);
      expect(s.caliberMm, 5.56);
      expect(s.rule, ScoringRule.inwardGauging);
      expect(s.clickUnit, ClickUnit.mil);
      expect(s.clickValue, 0.1);
      expect(s.weatherNote, 'Nắng, gió nhẹ');
      expect(s.templateJson, contains('concentric_default'));
    });

    test('lượt bắn: số thứ tự tự tăng; nháp → chốt điểm VERIFIED', () async {
      final sid = await newSession();
      final shooterId = await shooters.add(code: 'XT02', fullName: 'B');
      final r1 = await rounds.createDraft(sessionId: sid, declaredShots: 5, shooterId: shooterId);
      final r2 = await rounds.createDraft(sessionId: sid, declaredShots: 3);
      expect((await rounds.getById(r1))!.roundNumber, 1);
      expect((await rounds.getById(r2))!.roundNumber, 2);

      await rounds.updateImages(r1,
          baselineImagePath: '/a/b.jpg', afterImagePath: '/a/a.jpg', cornersJson: '[[0,0]]');
      final holes = [
        const BulletHole(id: 'h1', center: Point2D(1.5, -2.5), source: HoleSource.manual),
        const BulletHole(
          id: 'h2',
          center: Point2D(10, 4),
          confidence: 0.4,
          flags: {HoleFlag.suspectedOverlap},
          areaMm2: 80,
        ),
      ];
      await rounds.saveDraftHoles(r1, holes);

      var round = (await rounds.getById(r1))!;
      expect(round.status, RoundStatus.draft);
      expect(round.isVerified, isFalse);
      expect(round.holes, hasLength(2));
      expect(round.baselineImagePath, '/a/b.jpg');
      expect(round.afterImagePath, '/a/a.jpg');
      expect(round.totalScore, isNull);

      await rounds.verify(
        r1,
        holes: holes,
        holeScores: [10, 9],
        totalScore: 19,
        maxScore: 50,
        mpi: const Point2D(5.75, 0.75),
        extremeSpreadMm: 12.5,
      );
      round = (await rounds.getById(r1))!;
      expect(round.status, RoundStatus.verified);
      expect(round.totalScore, 19);
      expect(round.maxScore, 50);
      expect(round.mpi, const Point2D(5.75, 0.75));
      expect(round.extremeSpreadMm, 12.5);
      expect(round.verifiedAt, isNotNull);
      expect(round.shooterId, shooterId);
      expect(round.holes[0].source, HoleSource.manual);
      expect(round.holes[1].flags, {HoleFlag.suspectedOverlap});
      expect(round.holes[1].confidence, 0.4);
      expect(round.holes[1].areaMm2, 80);
      expect(round.holes[1].center, const Point2D(10, 4));
    });

    test('lưu lại lỗ đã chỉnh sửa sẽ thay thế danh sách cũ', () async {
      final sid = await newSession();
      final r = await rounds.createDraft(sessionId: sid, declaredShots: 2);
      await rounds.saveDraftHoles(r, const [
        BulletHole(id: 'a', center: Point2D(0, 0)),
        BulletHole(id: 'b', center: Point2D(1, 1)),
      ]);
      await rounds.saveDraftHoles(r, const [
        BulletHole(id: 'c', center: Point2D(2, 2)),
      ]);
      final holes = (await rounds.getById(r))!.holes;
      expect(holes.map((h) => h.id), ['c']);
    });

    test('chốt điểm lượt không tồn tại hoặc dữ liệu lệch → StorageFailure', () async {
      await expectLater(
        rounds.verify(999,
            holes: const [],
            holeScores: const [],
            totalScore: 0,
            maxScore: 0,
            mpi: null,
            extremeSpreadMm: null),
        throwsA(isA<StorageFailure>()),
      );
      expect(
        () => rounds.verify(1,
            holes: const [BulletHole(id: 'a', center: Point2D(0, 0))],
            holeScores: const [],
            totalScore: 0,
            maxScore: 0,
            mpi: null,
            extremeSpreadMm: null),
        throwsA(isA<StorageFailure>()),
      );
    });

    test('số viên khai báo phải > 0', () async {
      final sid = await newSession();
      expect(() => rounds.createDraft(sessionId: sid, declaredShots: 0),
          throwsA(isA<StorageFailure>()));
    });

    test('xoá buổi bắn xoá luôn lượt và lỗ (cascade)', () async {
      final sid = await newSession();
      final r = await rounds.createDraft(sessionId: sid, declaredShots: 1);
      await rounds.saveDraftHoles(r, const [BulletHole(id: 'a', center: Point2D(0, 0))]);
      await sessions.delete(sid);
      expect(await rounds.getById(r), isNull);
      expect(await db.select(db.holes).get(), isEmpty);
    });

    test('xoá xạ thủ không xoá lượt bắn (SET NULL)', () async {
      final sid = await newSession();
      final shooterId = await shooters.add(code: 'XT03', fullName: 'C');
      final r = await rounds.createDraft(sessionId: sid, declaredShots: 1, shooterId: shooterId);
      await shooters.delete(shooterId);
      final round = await rounds.getById(r);
      expect(round, isNotNull);
      expect(round!.shooterId, isNull);
    });
  });
}
