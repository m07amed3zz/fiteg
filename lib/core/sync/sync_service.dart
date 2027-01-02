import 'dart:convert';
import 'dart:math' as math;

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

/// Where the app's HTTP client comes from. Tests point this at a fake so a
/// whole sign-in and sync can run without a network.
http.Client Function() syncClientFactory = http.Client.new;

/// Talks to Supabase over its REST API with the public anon key plus the user's
/// own access token, so the app ships no secret and RLS does the scoping.
class SyncService {
  SyncService({http.Client? client}) : _client = client ?? syncClientFactory();
  final http.Client _client;

  String? _accessToken;
  String? _refreshToken;
  DateTime? _expiresAt;
  String? _userId;
  String? _email;

  bool get isSignedIn => _accessToken != null;
  String? get userId => _userId;
  String? get email => _email;
  DateTime? get expiresAt => _expiresAt;

  /// The session as it should be stored: everything needed to come back to the
  /// same account after the app is closed, without asking Google again.
  Map<String, String> get session => {
        if (_accessToken != null) 'access_token': _accessToken!,
        if (_refreshToken != null) 'refresh_token': _refreshToken!,
        if (_expiresAt != null) 'expires_at': '${_expiresAt!.millisecondsSinceEpoch}',
        if (_userId != null) 'user_id': _userId!,
        if (_email != null) 'email': _email!,
      };

  /// Comes back to a stored session without touching the network.
  void adopt(Map<String, String> stored) {
    _accessToken = stored['access_token'];
    _refreshToken = stored['refresh_token'];
    final at = int.tryParse(stored['expires_at'] ?? '');
    _expiresAt = at == null ? null : DateTime.fromMillisecondsSinceEpoch(at);
    _userId = stored['user_id'];
    _email = stored['email'];
  }

  bool get isExpired => _expiresAt != null && DateTime.now().isAfter(_expiresAt!.subtract(const Duration(minutes: 1)));

  /// Trades the refresh token for a fresh access token. Returns false when the
  /// account will not take it back, which is the only case that signs him out.
  Future<bool> refresh() async {
    final token = _refreshToken;
    if (token == null) return false;
    final res = await _client.post(
      Uri.parse('$kSupabaseUrl/auth/v1/token?grant_type=refresh_token'),
      headers: {'apikey': kSupabaseAnonKey, 'Content-Type': 'application/json'},
      body: jsonEncode({'refresh_token': token}),
    );
    if (res.statusCode != 200) {
      signOut();
      return false;
    }
    _readSession(jsonDecode(res.body) as Map<String, dynamic>);
    return true;
  }

  void _readSession(Map<String, dynamic> body) {
    _accessToken = body['access_token'] as String?;
    _refreshToken = (body['refresh_token'] as String?) ?? _refreshToken;
    final expiresIn = body['expires_in'];
    if (expiresIn is num) {
      _expiresAt = DateTime.now().add(Duration(seconds: expiresIn.toInt()));
    }
    final user = body['user'];
    if (user is Map) {
      _userId = user['id'] as String?;
      _email = user['email'] as String?;
    }
  }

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
    _readSession(jsonDecode(res.body) as Map<String, dynamic>);
  }

  void signOut() {
    _accessToken = null;
    _refreshToken = null;
    _expiresAt = null;
    _userId = null;
    _email = null;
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
    // A day of rows is a lot of documents: they go up in batches, so one huge
    // request cannot time out and lose the lot.
    const int batch = 150;
    for (int i = 0; i < rest.length; i += batch) {
      final List<SyncDoc> slice = rest.sublist(i, math.min(i + batch, rest.length));
      final res = await _client.post(
        Uri.parse('$kSupabaseUrl/rest/v1/docs?on_conflict=user_id,entity,id'),
        headers: {..._headers, 'Prefer': 'resolution=merge-duplicates,return=minimal'},
        // user_id goes on the row itself: RLS matches it against auth.uid(), and
        // the column may have no default on the server.
        body: jsonEncode(slice
            .map((d) => <String, dynamic>{...d.toRow(), if (_userId != null) 'user_id': _userId})
            .toList()),
      );
      if (res.statusCode >= 300) {
        throw SyncException(res.body, status: res.statusCode);
      }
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
