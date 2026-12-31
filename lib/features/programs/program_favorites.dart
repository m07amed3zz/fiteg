import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';

/// The systems he picked as his own, stored by program id. More than one is
/// allowed, and the list keeps the order he favourited them in.
class ProgramFavorites extends AsyncNotifier<List<String>> {
  static const String key = 'favorite_programs';

  @override
  Future<List<String>> build() async {
    final db = ref.watch(appDatabaseProvider);
    final rows = await db.db.query('app_settings', where: 'key = ?', whereArgs: [key], limit: 1);
    if (rows.isEmpty) return const <String>[];
    try {
      final raw = rows.first['value'] as String? ?? '[]';
      return (json.decode(raw) as List<Object?>).cast<String>();
    } catch (_) {
      return const <String>[];
    }
  }

  Future<void> toggle(String programId) async {
    final current = state.asData?.value ?? const <String>[];
    final next = current.contains(programId)
        ? [for (final id in current) if (id != programId) id]
        : [...current, programId];
    state = AsyncData(next);
    await ref.read(settingsDaoProvider).save(key, json.encode(next));
  }
}

final programFavoritesProvider = AsyncNotifierProvider<ProgramFavorites, List<String>>(ProgramFavorites.new);
