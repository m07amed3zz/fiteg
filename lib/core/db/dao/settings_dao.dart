import 'package:sqflite/sqflite.dart';

import '../../models/models.dart';
import '../app_database.dart';

class SettingsDao {
  SettingsDao(this._db);
  final AppDatabase _db;

  Future<AppSettings> load() async {
    final rows = await _db.db.query('app_settings');
    final map = {for (final r in rows) r['key'] as String: r['value'] as String?};
    return AppSettings(
      locale: map['locale'] ?? 'ar',
      themeMode: map['theme_mode'] ?? 'system',
      units: map['units'] ?? 'metric',
      displayName: map['display_name'] ?? '',
    );
  }

  Future<String?> get(String key) async {
    final rows = await _db.db.query('app_settings', where: 'key = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> save(String key, String value) async {
    await _db.db.insert(
      'app_settings',
      {'key': key, 'value': value, 'updated_at': DateTime.now().millisecondsSinceEpoch},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
