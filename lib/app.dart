import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme.dart';
import 'features/onboarding/welcome_screen.dart';
import 'features/shell/main_shell.dart';
import 'state/appearance.dart';
import 'state/providers.dart';
import 'l10n/tr.dart';

class HorizonApp extends ConsumerWidget {
  const HorizonApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance =
        ref.watch(appearanceProvider).valueOrNull ?? const AppearanceSettings();
    final language = appearance.resolvedLanguage;
    currentLanguage = language;

    return MaterialApp(
      // Changer de langue reconstruit toute l'interface.
      key: ValueKey(language),
      title: 'Horizon',
      debugShowCheckedModeBanner: false,
      locale: Locale(language.name),
      supportedLocales: const [Locale('fr'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: HorizonTheme.light(),
      darkTheme: appearance.theme == ThemeChoice.black
          ? HorizonTheme.black()
          : HorizonTheme.dark(),
      themeMode: switch (appearance.theme) {
        ThemeChoice.system => ThemeMode.system,
        ThemeChoice.light => ThemeMode.light,
        ThemeChoice.dark || ThemeChoice.black => ThemeMode.dark,
      },
      home: const _StartGate(),
    );
  }
}

/// Au démarrage : sans passeport de risque, on affiche le questionnaire ;
/// sinon on ouvre l'application.
class _StartGate extends ConsumerWidget {
  const _StartGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(riskProfileProvider);
    return profile.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (error, _) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(tr('Erreur au démarrage : {0}', [error])),
          ),
        ),
      ),
      data: (answers) =>
          answers == null ? const WelcomeScreen() : const MainShell(),
    );
  }
}
