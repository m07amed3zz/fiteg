import '../app_database.dart';

/// Water intake, one row per day. The table existed but nothing wrote to it,
/// so the home card could never show a number.
class WaterDao {
  WaterDao(this._db);
  final AppDatabase _db;

  static String keyFor(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';

  Future<double> today() async {
    final rows = await _db.db.query('water_logs', where: 'date_key = ?', whereArgs: [keyFor(DateTime.now())], limit: 1);
    if (rows.isEmpty) return 0;
    return (rows.first['amount_ml'] as num?)?.toDouble() ?? 0;
  }

  /// Water for one specific day, in glasses.
  Future<double> forDay(DateTime day) async {
    final rows = await _db.db.query('water_logs', where: 'date_key = ?', whereArgs: [keyFor(day)], limit: 1);
    if (rows.isEmpty) return 0;
    return (rows.first['amount_ml'] as num?)?.toDouble() ?? 0;
  }

  Future<void> add(double ml) async {
    final key = keyFor(DateTime.now());
    await _db.db.rawInsert(
      '''INSERT INTO water_logs (date_key, amount_ml, updated_at) VALUES (?, ?, ?)
         ON CONFLICT(date_key) DO UPDATE SET amount_ml = amount_ml + excluded.amount_ml, updated_at = excluded.updated_at''',
      [key, ml, DateTime.now().millisecondsSinceEpoch],
    );
  }
}
