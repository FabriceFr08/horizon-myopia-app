import 'package:flutter/material.dart';

import '../../core/brand.dart';
import '../../l10n/tr.dart';
import '../acuity/acuity_screen.dart';
import '../challenges/challenges_screen.dart';
import '../distance/distance_screen.dart';
import '../light_bank/light_bank_screen.dart';
import '../lighting_audit/lighting_audit_screen.dart';
import '../night_usage/night_usage_screen.dart';
import '../pause/pause_screen.dart';
import '../reminders/reminders_screen.dart';
import '../scroll/scroll_screen.dart';

/// Onglet « Outils » : les outils de prévention, rangés par usage.
class ToolsScreen extends StatelessWidget {
  const ToolsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    Widget section(String title, List<_Tool> tools) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
              child: Text(title, style: text.titleMedium),
            ),
            LayoutBuilder(
              builder: (context, c) {
                final w = (c.maxWidth - 12) / 2;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [for (final t in tools) SizedBox(width: w, child: t)],
                );
              },
            ),
          ],
        );

    return Scaffold(
      appBar: AppBar(title: Text(tr('Mes outils'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          const _ChallengeBanner(),
          section(tr('Au quotidien'), [
            _Tool(Icons.wb_sunny_rounded, Brand.light, tr('Banque de lumière'),
                tr('Ton temps à la lumière du jour'), const LightBankScreen()),
            _Tool(Icons.timer_rounded, Brand.pause, tr('Pause 20-20-20'),
                tr('Guidée, et vérifiée par la caméra'), const PauseScreen()),
          ]),
          section(tr('Mesurer'), [
            _Tool(Icons.straighten_rounded, Brand.distance, tr('Distance de lecture'),
                tr('La caméra mesure la distance yeux-écran'), const DistanceScreen()),
            _Tool(Icons.lightbulb_rounded, Brand.lighting, tr("Audit d'éclairage"),
                tr('Mesure la lumière de ton coin lecture'), const LightingAuditScreen()),
            _Tool(Icons.bedtime_rounded, Brand.nightUse, tr('Usage nocturne'),
                tr("Ton temps d'écran, surtout le soir"), const NightUsageScreen()),
            _Tool(Icons.swap_vert_rounded, Brand.scroll, tr('Score de défilement'),
                tr('Expérimental : ta façon de faire défiler'), const ScrollScreen()),
          ]),
          section(tr('Ma vue'), [
            _Tool(Icons.visibility_rounded, Brand.acuity, tr('Contrôle rapide de la vue'),
                tr('Vision de loin, œil par œil, à 3 m'), const AcuityScreen()),
            _Tool(Icons.notifications_rounded, Brand.reminders, tr('Rappels'),
                tr('Pauses, sorties, soirée'), const RemindersScreen()),
          ]),
        ],
      ),
    );
  }
}

class _Tool extends StatelessWidget {
  const _Tool(this.icon, this.color, this.title, this.subtitle, this.page);

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final Widget page;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context)
            .push(MaterialPageRoute<void>(builder: (_) => page)),
        child: SizedBox(
          height: 150,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconBadge(icon: icon, color: color),
                const Spacer(),
                Text(title,
                    style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(subtitle,
                    style: text.bodySmall,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bandeau des défis de la semaine, en tête de page.
class _ChallengeBanner extends StatelessWidget {
  const _ChallengeBanner();

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Brand.deepBlue, Brand.sky, Brand.teal],
          ),
        ),
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const ChallengesScreen()),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.emoji_events_rounded,
                      color: Color(0xFFFFD36E), size: 30),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('Défis de la semaine'),
                        style: const TextStyle(
                            color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        tr('Cinq défis, à partager avec tes proches'),
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
