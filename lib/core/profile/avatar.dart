import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers.dart';

/// Where the picture in the profile comes from, in the order he decided:
/// the one he chose himself, then the one on his Google account, then the
/// default mark.
class AvatarInfo {
  const AvatarInfo({this.customBase64, this.googleUrl});

  /// The picture he picked in the app. It is stored with his settings and it
  /// travels to his account, so a new phone shows the same face.
  final String? customBase64;

  /// The picture on the Google account, as the ID token reported it.
  final String? googleUrl;

  bool get hasCustom => customBase64 != null && customBase64!.isNotEmpty;

  bool get hasGoogle => googleUrl != null && googleUrl!.isNotEmpty;
}

final avatarProvider = FutureProvider<AvatarInfo>((ref) async {
  final settings = ref.watch(settingsDaoProvider);
  final String? custom = await settings.get(kProfilePhotoB64);
  final String? google = await settings.get(kGooglePhotoUrl);
  return AvatarInfo(
    customBase64: (custom == null || custom.isEmpty) ? null : custom,
    googleUrl: (google == null || google.isEmpty) ? null : google,
  );
});

const String kProfilePhotoB64 = 'profile_photo_b64';
const String kGooglePhotoUrl = 'google_photo_url';

/// The picture handling: shrink what he picked to something that fits in a row
/// of the account's data, store it, and forget it on request.
class AvatarService {
  AvatarService(this._ref);
  final Ref _ref;

  /// 192 px is four times the largest place the picture is drawn, so it stays
  /// sharp on a dense screen and still costs tens of kilobytes.
  static const int _side = 192;

  Future<void> savePicked(Uint8List bytes) async {
    final Uint8List png = await _shrink(bytes);
    await _ref.read(settingsDaoProvider).save(kProfilePhotoB64, base64Encode(png));
    _ref.invalidate(avatarProvider);
  }

  Future<void> rememberGoogle(String? url) async {
    if (url == null || url.isEmpty) return;
    await _ref.read(settingsDaoProvider).save(kGooglePhotoUrl, url);
    _ref.invalidate(avatarProvider);
  }

  Future<void> remove() async {
    await _ref.read(settingsDaoProvider).save(kProfilePhotoB64, '');
    _ref.invalidate(avatarProvider);
  }

  Future<Uint8List> _shrink(Uint8List bytes) async {
    final ui.Codec codec = await ui.instantiateImageCodec(bytes, targetWidth: _side, targetHeight: _side);
    final ui.FrameInfo frame = await codec.getNextFrame();
    final ByteData? data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    frame.image.dispose();
    codec.dispose();
    if (data == null) return bytes;
    return data.buffer.asUint8List();
  }
}

final avatarServiceProvider = Provider<AvatarService>((ref) => AvatarService(ref));

/// The picture itself: his own first, then Google's, then the mark.
class ProfileAvatar extends ConsumerWidget {
  const ProfileAvatar({super.key, this.size = 56, this.background});

  final double size;
  final Color? background;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AvatarInfo? info = ref.watch(avatarProvider).asData?.value;
    final Color fill = background ?? const Color(0x33000000);
    Widget fallback() => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
          child: Icon(Icons.person_rounded, color: const Color(0xFF1A1208), size: size * 0.5),
        );

    Widget clip(Widget child) => ClipOval(
          child: SizedBox(width: size, height: size, child: child),
        );

    if (info != null && info.hasCustom) {
      try {
        return clip(Image.memory(
          base64Decode(info.customBase64!),
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ));
      } catch (_) {
        // A picture that will not decode is the same as no picture.
      }
    }
    if (info != null && info.hasGoogle) {
      return clip(Image.network(
        info.googleUrl!,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (BuildContext context, Object error, StackTrace? stack) => fallback(),
      ));
    }
    return fallback();
  }
}
