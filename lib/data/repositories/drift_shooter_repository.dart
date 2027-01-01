import 'package:drift/drift.dart';

import '../../core/error/app_failure.dart';
import '../../domain/entities/session_models.dart';
import '../../domain/repositories/repositories.dart';
import '../db/app_database.dart';

class DriftShooterRepository implements ShooterRepository {
  DriftShooterRepository(this._db);

  final AppDatabase _db;

  Shooter _map(ShooterRow r) => Shooter(
        id: r.id,
        code: r.code,
        fullName: r.fullName,
        rank: r.rank,
        unit: r.unit,
      );

  @override
  Stream<List<Shooter>> watchAll() {
    final query = _db.select(_db.shooters)
      ..orderBy([(t) => OrderingTerm.asc(t.fullName)]);
    return query.watch().map((rows) => rows.map(_map).toList());
  }

  @override
  Future<Shooter?> getById(int id) async {
    final row = await (_db.select(_db.shooters)..where((t) => t.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _map(row);
  }

  @override
  Future<int> add({
    required String code,
    required String fullName,
    String? rank,
    String? unit,
  }) async {
    final trimmedCode = code.trim();
    final trimmedName = fullName.trim();
    if (trimmedCode.isEmpty || trimmedName.isEmpty) {
      throw const StorageFailure('Mã và họ tên xạ thủ không được để trống.');
    }
    try {
      return await _db.into(_db.shooters).insert(
            ShootersCompanion.insert(
              code: trimmedCode,
              fullName: trimmedName,
              rank: Value(rank?.trim().isEmpty ?? true ? null : rank!.trim()),
              unit: Value(unit?.trim().isEmpty ?? true ? null : unit!.trim()),
            ),
          );
    } on Exception catch (e) {
      if (e.toString().contains('UNIQUE')) {
        throw StorageFailure('Mã xạ thủ "$trimmedCode" đã tồn tại.', cause: e);
      }
      throw StorageFailure('Không thể lưu xạ thủ.', cause: e);
    }
  }

  @override
  Future<void> update(Shooter shooter) async {
    final updated = await (_db.update(_db.shooters)
          ..where((t) => t.id.equals(shooter.id)))
        .write(
      ShootersCompanion(
        code: Value(shooter.code),
        fullName: Value(shooter.fullName),
        rank: Value(shooter.rank),
        unit: Value(shooter.unit),
      ),
    );
    if (updated == 0) {
      throw const StorageFailure('Không tìm thấy xạ thủ cần cập nhật.');
    }
  }

  @override
  Future<void> delete(int id) async {
    await (_db.delete(_db.shooters)..where((t) => t.id.equals(id))).go();
  }
}
