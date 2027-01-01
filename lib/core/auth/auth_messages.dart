import 'dart:async';
import 'dart:io';

import 'auth/google_auth.dart';
import 'sync/sync_service.dart';

/// What the sign-in screen and the account card say when a sign-in fails.
///
/// One line for every failure left him staring at «تعذّر تسجيل الدخول» with no
/// way to tell whether the fault was his account, his phone, the build he
/// installed, or the network. Every case now names itself, and the cases the
/// app cannot name carry their code so the next message is worth something.
///
/// Returns null when there is nothing to say (he cancelled).
String? signInFailureMessage(Object error, {required bool arabic}) {
  String pick(String ar, String en) => arabic ? ar : en;

  if (error is GoogleAuthUnavailable) {
    return error.reason == 'client_id_missing'
        ? pick('النسخة دي مش متظبطة لتسجيل الدخول بجوجل.', 'This build has no Google client ID.')
        : pick('تسجيل الدخول بجوجل متاح على أندرويد بس.', 'Google sign-in works on Android only.');
  }
  if (error is GoogleAuthFailure) {
    final code = error.code;
    final detail = error.message.toUpperCase();
    if (code == 'canceled') return null;
    if (code == 'no_credentials') {
      return pick(
        'مفيش حساب جوجل على الموبايل. ضيف حساب من إعدادات الأندرويد وجرّب تاني.',
        'No Google account on this phone. Add one in Android settings and try again.',
      );
    }
    if (code == 'provider_config') {
      return pick(
        'خدمات جوجل بلاي مش متاحة أو محتاجة تحديث على الموبايل ده.',
        'Google Play services is missing or needs an update on this phone.',
      );
    }
    if (code == 'unsupported') {
      return pick(
        'الموبايل ده مش بيدعم تسجيل الدخول بجوجل بالطريقة اللي التطبيق بيستخدمها.',
        'This phone does not support the Google sign-in this app uses.',
      );
    }
    if (code == 'empty') {
      return pick('جوجل رجّعت رد فاضي. جرّب تاني.', 'Google returned no token. Try again.');
    }
    if (detail.contains('DEVELOPER_ERROR') || detail.contains('10:')) {
      return pick(
        'جوجل رافضة النسخة دي من التطبيق: بصمة التوقيع مش مسجّلة عندها. نزّل أحدث نسخة من FitEG.',
        'Google rejected this build: its signing certificate is not registered. Install the latest FitEG build.',
      );
    }
    return pick(
      'تعذّر تسجيل الدخول بجوجل ($code). ابعتلي الكود ده.',
      'Google sign-in failed ($code). Send me that code.',
    );
  }
  if (error is SyncException) {
    final status = error.status;
    return pick(
      'الدخول بجوجل نجح، بس السحابة رفضت الجلسة${status == null ? '' : ' (كود $status)'}. جرّب تاني.',
      'Google sign-in worked, but the cloud refused the session${status == null ? '' : ' (code $status)'}. Try again.',
    );
  }
  if (error is SocketException || error is TimeoutException || error is HttpException) {
    return pick('مفيش اتصال بالإنترنت. جرّب تاني.', 'No internet connection. Try again.');
  }
  final name = error.runtimeType.toString();
  return pick(
    'تعذّر تسجيل الدخول ($name). ابعتلي الاسم ده.',
    'Sign-in failed ($name). Send me that name.',
  );
}
