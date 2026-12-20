import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/brand.dart';
import '../../core/theme.dart';
import '../../l10n/tr.dart';
import '../../state/appearance.dart';
import 'risk_passport_screen.dart';

/// Premier écran : présentation d'Horizon, avant le passeport de risque.
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(appearanceProvider).valueOrNull;

    Widget feature(IconData icon, String title, String subtitle) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: const Color(0xFFFFD36E)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
                    Text(subtitle, style: const TextStyle(color: Colors.white70)),
                  ],
                ),
              ),
            ],
          ),
        );

    Widget langButton(AppLanguage l, String label) {
      final selected = (appearance?.resolvedLanguage ?? currentLanguage) == l;
      return TextButton(
        style: TextButton.styleFrom(
          foregroundColor: selected ? Colors.white : Colors.white60,
          textStyle: TextStyle(fontWeight: selected ? FontWeight.w800 : FontWeight.w400),
        ),
        onPressed: () => ref.read(appearanceProvider.notifier).save(
              AppearanceSettings(theme: appearance?.theme ?? ThemeChoice.system, language: l),
            ),
        child: Text(label),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: Brand.dawn),
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, c) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight),
                  child: IntrinsicHeight(
                    child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      langButton(AppLanguage.fr, 'FR'),
                      langButton(AppLanguage.en, 'EN'),
                    ],
                  ),
                  const Spacer(),
                  const Center(child: HorizonLogo(size: 120)),
                  const SizedBox(height: 12),
                  const Center(
                    child: Text(
                      'Horizon',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 40,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tr('Prends soin de ta vue, chaque jour.'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 17),
                  ),
                  const Spacer(),
                  feature(Icons.wb_sunny_rounded, tr('Plus de lumière du jour'),
                      tr('Le geste de prévention le mieux prouvé.')),
                  feature(Icons.visibility_rounded, tr('De bonnes habitudes d’écran'),
                      tr('Pauses, distance, éclairage et soirées.')),
                  feature(Icons.description_rounded, tr('Un suivi à partager'),
                      tr('Test de vue et rapport PDF pour ton ophtalmo.')),
                  const SizedBox(height: 8),
                  Text(
                    tr('Tes données restent sur ton téléphone.'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Brand.deepBlue,
                    ),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const RiskPassportScreen()),
                    ),
                    child: Text(tr('Commencer')),
                  ),
                ],
              ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
