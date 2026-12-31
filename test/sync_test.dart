import 'package:fiteg/core/sync/sync_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('session merge unions sets and keeps the newer fields', () {
    final t0 = DateTime.utc(2026, 12, 30, 8);
    final t1 = t0.add(const Duration(minutes: 10));
    final local = {
      'name': 'Push A',
      'sets': [
        {'id': 's1', 'setIndex': 0, 'weight': 60, 'reps': 10},
        {'id': 's2', 'setIndex': 1, 'weight': 65, 'reps': 8},
      ],
    };
    final remote = {
      'name': 'Push A (edited)',
      'sets': [
        {'id': 's2', 'setIndex': 1, 'weight': 70, 'reps': 8},
        {'id': 's3', 'setIndex': 2, 'weight': 70, 'reps': 6},
      ],
    };
    final merged = mergeSessionDocs(local, t0, remote, t1);
    expect(merged['name'], 'Push A (edited)');
    final sets = (merged['sets'] as List).cast<Map<String, dynamic>>();
    expect(sets.map((s) => s['id']), ['s1', 's2', 's3']);
    // The newer copy of s2 wins.
    expect(sets.firstWhere((s) => s['id'] == 's2')['weight'], 70);
  });

  test('a newer local copy keeps its own fields but still gains remote sets', () {
    final t0 = DateTime.utc(2026, 12, 30, 9);
    final t1 = t0.subtract(const Duration(minutes: 5));
    final merged = mergeSessionDocs(
      {
        'name': 'Legs',
        'sets': [
          {'id': 'a', 'setIndex': 0},
        ],
      },
      t0,
      {
        'name': 'Legs old',
        'sets': [
          {'id': 'b', 'setIndex': 1},
        ],
      },
      t1,
    );
    expect(merged['name'], 'Legs');
    expect((merged['sets'] as List).length, 2);
  });

  test('duplicate set ids are dropped on the way in', () {
    final cleaned = dedupeSessionSets({
      'sets': [
        {'id': 's2', 'setIndex': 1},
        {'id': 's1', 'setIndex': 0},
        {'id': 's2', 'setIndex': 1, 'weight': 99},
      ],
    });
    final sets = (cleaned['sets'] as List).cast<Map<String, dynamic>>();
    expect(sets.map((s) => s['id']), ['s1', 's2']);
    expect(sets.last['weight'], isNull);
  });

  test('docs round-trip through the wire format', () {
    final doc = SyncDoc(
      entity: 'session',
      id: 'sess-1',
      data: {'name': 'Push A'},
      updatedAt: DateTime.utc(2026, 12, 30, 10, 30),
      deleted: false,
    );
    final back = SyncDoc.fromRow({...doc.toRow(), 'data': doc.data});
    expect(back.entity, 'session');
    expect(back.id, 'sess-1');
    expect(back.updatedAt, doc.updatedAt);
    expect(back.deleted, isFalse);
  });
}
