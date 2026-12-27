import 'package:drift/drift.dart';

import '../../core/error/app_failure.dart';
import '../../core/geometry/point2d.dart';
import '../../domain/entities/bullet_hole.dart';
import '../../domain/entities/enums.dart';
import '../../domain/entities/session_models.dart';
import '../../domain/repositories/repositories.dart';
import '../db/app_database.dart';

class DriftRoundRepository implements RoundRepository {
  DriftRoundRepository(this._db);

  final AppDatabase _db;

  static String _encodeFlags(Set<HoleFlag> flags) =>
      flags.map((f) => f.dbValue).join(',');

  static Set<HoleFlag> _decodeFlags(String raw) => {
        for (final part in raw.split(','))
          if (part.isNotEmpty) ?HoleFlag.tryFromDbValue(part),
      };

  BulletHole _mapHole(HoleRow r) => BulletHole(
        id: r.holeKey,
        center: Point2D(r.xMm, r.yMm),
        confidence: r.confidence,
        source: HoleSource.fromDbValue(r.source),
        flags: _decodeFlags(r.flags),
        areaMm2: r.areaMm2,
      );

  ShotRound _map(RoundRow r, List<HoleRow> holes) => ShotRound(
        id: r.id,
        sessionId: r.sessionId,
        shooterId: r.shooterId,
        roundNumber: r.roundNumber,
        declaredShots: r.declaredShots,
        status: RoundStatus.fromDbValue(r.status),
        baselineImagePath: r.baselineImagePath,
        afterImagePath: r.afterImagePath,
        rectifiedImagePath: r.rectifiedImagePath,
        markedImagePath: r.markedImagePath,
        cornersJson: r.cornersJson,
        holes: (holes.toList()..sort((a, b) => a.orderIndex.compareTo(b.orderIndex)))
            .map(_mapHole)
            .toList(),
        totalScore: r.totalScore,
        maxScore: r.maxScore,
        mpi: (r.mpiXMm != null && r.mpiYMm != null)
            ? Point2D(r.mpiXMm!, r.mpiYMm!)
            : null,
        extremeSpreadMm: r.extremeSpreadMm,
        createdAt: r.createdAt,
        verifiedAt: r.verifiedAt,
      );

  Future<ShotRound> _load(RoundRow row) async {
    final holes = await (_db.select(_db.holes)
          ..where((t) => t.roundId.equals(row.id)))
        .get();
    return _map(row, holes);
  }

  @override
  Stream<List<ShotRound>> watchBySession(int sessionId) {
    final query = _db.select(_db.rounds)
      ..where((t) => t.sessionId.equals(sessionId))
      ..orderBy([(t) => OrderingTerm.asc(t.roundNumber)]);
    return query.watch().asyncMap((rows) => Future.wait(rows.map(_load)));
  }

  @override
  Future<ShotRound?> getById(int id) async {
    final row = await (_db.select(_db.rounds)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _load(row);
  }

  @override
  Future<int> createDraft({
    required int sessionId,
    required int declaredShots,
    int? shooterId,
  }) {
    if (declaredShots <= 0) {
      throw const StorageFailure('Số viên khai báo phải lớn hơn 0.');
    }
    return _db.transaction(() async {
      final maxExpr = _db.rounds.roundNumber.max();
      final result = await (_db.selectOnly(_db.rounds)
            ..addColumns([maxExpr])
            ..where(_db.rounds.sessionId.equals(sessionId)))
          .getSingle();
      final next = (result.read(maxExpr) ?? 0) + 1;
      return _db.into(_db.rounds).insert(
            RoundsCompanion.insert(
              sessionId: sessionId,
              shooterId: Value(shooterId),
              roundNumber: next,
              declaredShots: declaredShots,
            ),
          );
    });
  }

  @override
  Future<void> updateImages(
    int roundId, {
    String? baselineImagePath,
    String? afterImagePath,
    String? rectifiedImagePath,
    String? markedImagePath,
    String? cornersJson,
  }) async {
    await (_db.update(_db.rounds)..where((t) => t.id.equals(roundId))).write(
      RoundsCompanion(
        baselineImagePath: Value.absentIfNull(baselineImagePath),
        afterImagePath: Value.absentIfNull(afterImagePath),
        rectifiedImagePath: Value.absentIfNull(rectifiedImagePath),
        markedImagePath: Value.absentIfNull(markedImagePath),
        cornersJson: Value.absentIfNull(cornersJson),
      ),
    );
  }

  Future<void> _replaceHoles(
    int roundId,
    List<BulletHole> holes,
    List<int>? scores,
  ) async {
    await (_db.delete(_db.holes)..where((t) => t.roundId.equals(roundId))).go();
    await _db.batch((batch) {
      batch.insertAll(_db.holes, [
        for (var i = 0; i < holes.length; i++)
          HolesCompanion.insert(
            roundId: roundId,
            holeKey: holes[i].id,
            orderIndex: i,
            xMm: holes[i].xMm,
            yMm: holes[i].yMm,
            confidence: Value(holes[i].confidence),
            source: holes[i].source.dbValue,
            flags: Value(_encodeFlags(holes[i].flags)),
            areaMm2: Value(holes[i].areaMm2),
            score: Value(scores?[i]),
          ),
      ]);
    });
  }

  Future<void> _ensureExists(int roundId) async {
    final exists = await (_db.select(_db.rounds)
          ..where((t) => t.id.equals(roundId)))
        .getSingleOrNull();
    if (exists == null) {
      throw const StorageFailure('Không tìm thấy lượt bắn.');
    }
  }

  @override
  Future<void> saveDraftHoles(int roundId, List<BulletHole> holes) {
    return _db.transaction(() async {
      await _ensureExists(roundId);
      await _replaceHoles(roundId, holes, null);
    });
  }

  @override
  Future<void> verify(
    int roundId, {
    required List<BulletHole> holes,
    required List<int> holeScores,
    required int totalScore,
    required int maxScore,
    required Point2D? mpi,
    required double? extremeSpreadMm,
  }) {
    if (holes.length != holeScores.length) {
      throw const StorageFailure('Số lỗ đạn và số điểm không khớp nhau.');
    }
    return _db.transaction(() async {
      await _ensureExists(roundId);
      await _replaceHoles(roundId, holes, holeScores);
      await (_db.update(_db.rounds)..where((t) => t.id.equals(roundId))).write(
        RoundsCompanion(
          status: Value(RoundStatus.verified.dbValue),
          totalScore: Value(totalScore),
          maxScore: Value(maxScore),
          mpiXMm: Value(mpi?.x),
          mpiYMm: Value(mpi?.y),
          extremeSpreadMm: Value(extremeSpreadMm),
          verifiedAt: Value(DateTime.now()),
        ),
      );
    });
  }

  @override
  Future<void> delete(int id) async {
    await (_db.delete(_db.rounds)..where((t) => t.id.equals(id))).go();
  }
}
