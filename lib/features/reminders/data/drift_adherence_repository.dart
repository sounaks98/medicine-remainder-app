import 'package:medicine_remainder_app/data/database/app_database.dart';
import 'package:uuid/uuid.dart';

class DriftAdherenceRepository {
  DriftAdherenceRepository(this._db, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final AppDatabase _db;
  final Uuid _uuid;

  Future<void> record({
    required String userId,
    required String reminderEventId,
    required String status,
    DateTime? recordedAt,
  }) async {
    final at = (recordedAt ?? DateTime.now()).toUtc();
    await _db.into(_db.adherenceEntries).insert(
          AdherenceEntriesCompanion.insert(
            id: _uuid.v4(),
            userId: userId,
            reminderEventId: reminderEventId,
            status: status,
            recordedAt: at,
          ),
        );
  }
}