import 'dart:convert';

import 'package:http/http.dart' as http;

import 'supabase_config.dart';

/// One synced row: a document the app owns, keyed by entity + id.
class SyncDoc {
  const SyncDoc({
    required this.entity,
    required this.id,
    required this.data,
    required this.updatedAt,
    this.deleted = false,
  });

  final String entity;
  final String id;
  final Map<String, dynamic> data;
  final DateTime updatedAt;
  final bool deleted;

  Map<String, dynamic> toRow() => {
        'entity': entity,
        'id': id,
        'data': data,
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'deleted': deleted,
      };

  static SyncDoc fromRow(Map<String, dynamic> row) => SyncDoc(
        entity: row['entity'] as String,
        id: row['id'] as String,
        data: Map<String, dynamic>.from(row['data'] as Map),
        updatedAt: DateTime.parse(row['updated_at'] as String),
        deleted: (row['deleted'] as bool?) ?? false,
      );
}

/// Merge two copies of the same session document: the newer row wins, and the
/// two `sets` arrays are unioned by set id so a session logged on two phones
/// keeps every set instead of losing one side.
Map<String, dynamic> mergeSessionDocs(
  Map<String, dynamic> local,
  DateTime localUpdated,
  Map<String, dynamic> remote,
  DateTime remoteUpdated,
) {
  final newer = remoteUpdated.isAfter(localUpdated) ? remote : local;
  final sets = <String, Map<String, dynamic>>{};
  for (final source in [local['sets'], remote['sets']]) {
    if (source is List) {
      for (final s in source) {
        if (s is Map) {
          final id = (s['id'] ?? s['setId'] ?? '').toString();
          if (id.isNotEmpty) sets[id] = Map<String, dynamic>.from(s);
        }
      }
    }
  }
  final merged = Map<String, dynamic>.from(newer);
  merged['sets'] = sets.values.toList()..sort((a, b) => ((a['setIndex'] as num?) ?? 0).compareTo((b['setIndex'] as num?) ?? 0));
  return merged;
}

/// Drops duplicate sets (same set id) from a session document, keeping the
/// first occurrence of each id and sorting by setIndex. The server function is
/// the authority; this only guarantees the UI never sees a duplicate.
Map<String, dynamic> dedupeSessionSets(Map<String, dynamic> data) {
  final sets = data['sets'];
  if (sets is! List) return data;
  final byId = <String, Map<String, dynamic>>{};
  for (final s in sets) {
    if (s is Map) {
      final id = (s['id'] ?? s['setId'] ?? '').toString();
      if (id.isNotEmpty && !byId.containsKey(id)) byId[id] = Map<String, dynamic>.from(s);
    }
  }
  final out = Map<String, dynamic>.from(data);
  out['sets'] = byId.values.toList()
    ..sort((a, b) => ((a['setIndex'] as num?) ?? 0).compareTo((b['setIndex'] as num?) ?? 0));
  return out;
}

class SyncException implements Exception {
  const SyncException(this.message, {this.status});
  final String message;
  final int? status;
  @override
  String toString() => 'SyncException($status): $message';
}

/// Talks to Supabase over its REST API with the public anon key plus the user's
/// own access token, so the app ships no secret and RLS does the scoping.
class SyncService {
  SyncService({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  String? _accessToken;
  String? _userId;

  bool get isSignedIn => _accessToken != null;
  String? get userId => _userId;

  Map<String, String> get _headers => {
        'apikey': kSupabaseAnonKey,
        'Content-Type': 'application/json',
        if (_accessToken != null) 'Authorization': 'Bearer $_accessToken',
      };

  /// Exchanges a Google ID token from Credential Manager for a Supabase session.
  Future<void> signInWithGoogleIdToken(String idToken) async {
    if (!supabaseConfigured) {
      throw const SyncException('supabase_not_configured');
    }
    final res = await _client.post(
      Uri.parse('$kSupabaseUrl/auth/v1/token?grant_type=id_token'),
      headers: {'apikey': kSupabaseAnonKey, 'Content-Type': 'application/json'},
      body: jsonEncode({'provider': 'google', 'id_token': idToken}),
    );
    if (res.statusCode != 200) {
      throw SyncException(res.body, status: res.statusCode);
    }
    final body = jsonDecode(res.body) as Map<String, dynamic>;
    _accessToken = body['access_token'] as String?;
    final user = body['user'];
    _userId = user is Map ? user['id'] as String? : null;
  }

  void signOut() {
    _accessToken = null;
    _userId = null;
  }

  /// Upserts documents. Conflicts resolve on updated_at, so an older copy never
  /// overwrites a newer one. Sessions go through `merge_session` instead, so two
  /// phones that logged into the same session keep the union of their sets.
  Future<void> push(List<SyncDoc> docs) async {
    if (docs.isEmpty) return;
    if (_accessToken == null) throw const SyncException('not_signed_in');

    for (final doc in docs.where((d) => d.entity == 'session')) {
      final res = await _client.post(
        Uri.parse('$kSupabaseUrl/rest/v1/rpc/merge_session'),
        headers: _headers,
        body: jsonEncode({
          'p_id': doc.id,
          'p_data': doc.data,
          'p_updated': doc.updatedAt.toUtc().toIso8601String(),
        }),
      );
      if (res.statusCode >= 300) {
        throw SyncException(res.body, status: res.statusCode);
      }
    }

    final rest = docs.where((d) => d.entity != 'session').toList();
    if (rest.isEmpty) return;
    final res = await _client.post(
      Uri.parse('$kSupabaseUrl/rest/v1/docs?on_conflict=user_id,entity,id'),
      headers: {..._headers, 'Prefer': 'resolution=merge-duplicates,return=minimal'},
      // user_id goes on the row itself: RLS matches it against auth.uid(), and
      // the column may have no default on the server.
      body: jsonEncode(rest
          .map((d) => <String, dynamic>{...d.toRow(), if (_userId != null) 'user_id': _userId})
          .toList()),
    );
    if (res.statusCode >= 300) {
      throw SyncException(res.body, status: res.statusCode);
    }
  }

  /// Everything changed after [since], newest first.
  Future<List<SyncDoc>> pull({DateTime? since}) async {
    if (_accessToken == null) throw const SyncException('not_signed_in');
    final query = {
      'select': 'entity,id,data,updated_at,deleted',
      'order': 'updated_at.asc',
      if (since != null) 'updated_at': 'gt.${since.toUtc().toIso8601String()}',
    };
    final res = await _client.get(
      Uri.parse('$kSupabaseUrl/rest/v1/docs').replace(queryParameters: query),
      headers: _headers,
    );
    if (res.statusCode != 200) {
      throw SyncException(res.body, status: res.statusCode);
    }
    final rows = jsonDecode(res.body) as List;
    return rows.map((r) {
      final doc = SyncDoc.fromRow(Map<String, dynamic>.from(r as Map));
      if (doc.entity != 'session') return doc;
      return SyncDoc(entity: doc.entity, id: doc.id, data: dedupeSessionSets(doc.data), updatedAt: doc.updatedAt, deleted: doc.deleted);
    }).toList();
  }

  void close() => _client.close();
}
