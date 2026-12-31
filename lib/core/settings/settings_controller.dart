import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/models.dart';
import '../providers.dart';

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.read(initialSettingsProvider);

  Future<void> setLocale(String locale) async {
    state = state.copyWith(locale: locale);
    await ref.read(settingsDaoProvider).save('locale', locale);
  }

  Future<void> setThemeMode(String mode) async {
    state = state.copyWith(themeMode: mode);
    await ref.read(settingsDaoProvider).save('theme_mode', mode);
  }

  Future<void> setUnits(String units) async {
    state = state.copyWith(units: units);
    await ref.read(settingsDaoProvider).save('units', units);
  }

  Future<void> setDisplayName(String name) async {
    state = state.copyWith(displayName: name);
    await ref.read(settingsDaoProvider).save('display_name', name);
  }
}
