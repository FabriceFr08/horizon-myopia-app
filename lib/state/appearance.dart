import 'dart:convert';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme.dart';
import '../l10n/tr.dart';
import '../platform/native_bridge.dart';
import 'providers.dart';

/// Apparence et langue choisies par l'utilisateur.
class AppearanceSettings {
  const AppearanceSettings({this.theme = ThemeChoice.system, this.language});

  final ThemeChoice theme;

  /// null : langue du téléphone (français par défaut, anglais si le
  /// téléphone est en anglais).
  final AppLanguage? language;

  AppLanguage get resolvedLanguage {
    if (language != null) return language!;
    final code = PlatformDispatcher.instance.locale.languageCode;
    return code == 'en' ? AppLanguage.en : AppLanguage.fr;
  }

  Map<String, Object?> toMap() => {'theme': theme.name, 'language': language?.name};

  factory AppearanceSettings.fromMap(Map<String, Object?> m) {
    final t = m['theme'] as String?;
    final l = m['language'] as String?;
    return AppearanceSettings(
      theme: ThemeChoice.values.where((v) => v.name == t).firstOrNull ?? ThemeChoice.system,
      language: AppLanguage.values.where((v) => v.name == l).firstOrNull,
    );
  }
}

class AppearanceNotifier extends AsyncNotifier<AppearanceSettings> {
  static const _key = 'appearance';

  @override
  Future<AppearanceSettings> build() async {
    final repo = await ref.watch(settingsRepositoryProvider.future);
    final raw = await repo.get(_key);
    final s = raw == null
        ? const AppearanceSettings()
        : AppearanceSettings.fromMap(jsonDecode(raw) as Map<String, Object?>);
    currentLanguage = s.resolvedLanguage;
    return s;
  }

  Future<void> save(AppearanceSettings s) async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    await repo.set(_key, jsonEncode(s.toMap()));
    final languageChanged = s.resolvedLanguage != currentLanguage;
    currentLanguage = s.resolvedLanguage;
    state = AsyncData(s);
    if (languageChanged) {
      // Les notifications sont écrites par Android : on lui renvoie les textes.
      try {
        final reminders = await ref.read(reminderSettingsProvider.future);
        if (reminders.anyEnabled) await NativeBridge.scheduleReminders(reminders);
      } catch (_) {}
    }
  }
}

final appearanceProvider =
    AsyncNotifierProvider<AppearanceNotifier, AppearanceSettings>(
  AppearanceNotifier.new,
);

/// Onglet affiché, conservé quand l'app se reconstruit (changement de langue).
final tabIndexProvider = StateProvider<int>((ref) => 0);
