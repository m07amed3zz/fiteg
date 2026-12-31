import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'auth_config.dart';

/// A Google account returned by Credential Manager.
class GoogleAccount {
  const GoogleAccount({
    required this.idToken,
    required this.email,
    this.displayName = '',
    this.photoUrl,
  });

  final String idToken;
  final String email;
  final String displayName;
  final String? photoUrl;

  Map<String, dynamic> toJson() => {
        'idToken': idToken,
        'email': email,
        'displayName': displayName,
        if (photoUrl != null) 'photoUrl': photoUrl,
      };
}

/// Thrown when sign-in cannot run: no client ID yet, or not on Android.
class GoogleAuthUnavailable implements Exception {
  const GoogleAuthUnavailable(this.reason);
  final String reason;
  @override
  String toString() => 'GoogleAuthUnavailable($reason)';
}

/// Thrown when Google or the system rejects the sign-in.
class GoogleAuthFailure implements Exception {
  const GoogleAuthFailure(this.code, this.message);
  final String code;
  final String message;
  @override
  String toString() => 'GoogleAuthFailure($code: $message)';
}

/// Google sign-in through Android Credential Manager (androidx.credentials +
/// googleid). No browser, no Custom Tab, no WebView: the system account sheet
/// comes up from the bottom of the screen.
class GoogleAuth {
  static const MethodChannel _channel = MethodChannel('fiteg/google_auth');

  /// Both clients are registered for the same project, so a missing Android
  /// client means the Google Cloud setup is still incomplete.
  static bool get isConfigured =>
      !kGoogleServerClientId.startsWith('REPLACE_ME') &&
      !kGoogleAndroidClientId.startsWith('REPLACE_ME');

  static bool get isSupported => !kIsWeb && Platform.isAndroid;

  static Future<GoogleAccount> signIn() async {
    if (!isConfigured) {
      throw const GoogleAuthUnavailable('client_id_missing');
    }
    if (!isSupported) {
      throw const GoogleAuthUnavailable('platform');
    }
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'signIn',
        {'serverClientId': kGoogleServerClientId},
      );
      if (raw == null || (raw['idToken'] as String?)?.isEmpty != false) {
        throw const GoogleAuthFailure('empty', 'No ID token returned');
      }
      return GoogleAccount(
        idToken: raw['idToken'] as String,
        email: (raw['email'] as String?) ?? '',
        displayName: (raw['displayName'] as String?) ?? '',
        photoUrl: raw['photoUrl'] as String?,
      );
    } on MissingPluginException {
      throw const GoogleAuthUnavailable('platform');
    } on PlatformException catch (e) {
      if (e.code == 'canceled') {
        throw const GoogleAuthFailure('canceled', 'canceled');
      }
      throw GoogleAuthFailure(e.code, e.message ?? '');
    }
  }

  static Future<void> signOut() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<bool>('signOut');
    } on PlatformException {
      // Nothing to clear.
    } on MissingPluginException {
      // Not running with the Android host.
    }
  }
}
