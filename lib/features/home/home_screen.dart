import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/brand.dart';
import '../../domain/daily_metrics.dart';
import '../../l10n/tr.dart';
import '../../state/providers.dart';
import '../distance/distance_screen.dart';
import '../light_bank/light_bank_screen.dart';
import '../night_usage/night_usage_screen.dart';
import '../pause/pause_screen.dart';

/// Accueil : en-tête « ciel », score du jour, raccourcis et jauges.
///
/// Données lues : les mesures du jour (todayMetricsProvider) et le profil
/// de risque (riskAssessmentProvider). Le score de 0 à 100 est calculé par
/// dailyScore() dans lib/domain/daily_metrics.dart. Cet écran n'enregistre
/// rien : il affiche et renvoie vers les outils.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayMetricsProvider);
    final assessment = ref.watch(riskAssessmentProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        body: today.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text(tr('Erreur : {0}', [e]))),
          data: (m) => RefreshIndicator(
            onRefresh: () async => ref.invalidate(todayMetricsProvider),
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _Header(score: dailyScore(m)),
                Transform.translate(
                  offset: const Offset(0, -28),
                  child: const _QuickActions(),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (assessment?.suggestConsultation ?? false) ...[
                        const _ConsultBanner(),
                        const SizedBox(height: 12),
                      ],
                      _MetricsGrid(m: m),
                      const SizedBox(height: 12),
                      const _TipCard(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- en-tête

class _Header extends StatelessWidget {
  const _Header({required this.score});
  final int score;

  static String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return tr('Bonjour');
    if (h < 18) return tr('Bon après-midi');
    return tr('Bonsoir');
  }

  static String _date() {
    final d = DateTime.now();
    final days = tr('lundi,mardi,mercredi,jeudi,vendredi,samedi,dimanche').split(',');
    final months = tr('janvier,février,mars,avril,mai,juin,juillet,août,septembre,octobre,novembre,décembre')
        .split(',');
    return tr('{0} {1} {2}', [days[d.weekday - 1], d.day, months[d.month - 1]]);
  }

  static String _scoreLabel(int s) {
    if (s >= 80) return tr('Excellente journée pour tes yeux');
    if (s >= 60) return tr('Belle journée, continue');
    if (s >= 30) return tr('Encore un effort aujourd’hui');
    return tr('La journée ne fait que commencer');
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      decoration: BoxDecoration(
        gradient: Brand.skyFor(context),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      padding: EdgeInsets.fromLTRB(20, top + 12, 20, 52),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const HorizonLogo(size: 30),
              const SizedBox(width: 8),
              Text(
                'Horizon',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            _greeting(),
            style: Theme.of(context)
                .textTheme
                .headlineMedium
                ?.copyWith(color: Colors.white),
          ),
          Text(
            _date(),
            style: Theme.of(context)
                .textTheme
                .bodyMedium
                ?.copyWith(color: Colors.white70),
          ),
          const SizedBox(height: 20),
          Center(child: _ScoreRing(score: score)),
          const SizedBox(height: 12),
          Center(
            child: Text(
              _scoreLabel(score),
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScoreRing extends StatelessWidget {
  const _ScoreRing({required this.score});
  final int score;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: score / 100),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => SizedBox(
        width: 168,
        height: 168,
        child: CustomPaint(
          painter: _RingPainter(v),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${(v * 100).round()}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 52,
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tr('score du jour'),
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value);
  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final stroke = size.width * 0.085;
    final arcRect = rect.deflate(stroke / 2);
    canvas.drawArc(
      arcRect,
      0,
      2 * pi,
      false,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (value <= 0) return;
    canvas.drawArc(
      arcRect,
      -pi / 2,
      2 * pi * value.clamp(0.0, 1.0),
      false,
      Paint()
        ..shader = const SweepGradient(
          startAngle: -pi / 2,
          endAngle: 3 * pi / 2,
          colors: [Color(0xFFFFD36E), Brand.sun, Brand.coral],
        ).createShader(arcRect)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value;
}

// ------------------------------------------------------------ raccourcis

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    void open(Widget page) => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));

    Widget action(IconData icon, Color color, String label, Widget page) =>
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => open(page),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                children: [
                  IconBadge(icon: icon, color: color, size: 46),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .labelMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        elevation: 6,
        shadowColor: Colors.black26,
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              action(Icons.wb_sunny_rounded, Brand.light, tr('Je sors'),
                  const LightBankScreen()),
              action(Icons.timer_rounded, Brand.pause, tr('Pause 20 s'),
                  const PauseScreen()),
              action(Icons.straighten_rounded, Brand.distance, tr('Distance'),
                  const DistanceScreen()),
            ],
          ),
        ),
      ),
    );
  }
}

// --------------------------------------------------------------- jauges

class _MetricsGrid extends StatelessWidget {
  const _MetricsGrid({required this.m});
  final DailyMetrics m;

  @override
  Widget build(BuildContext context) {
    void open(Widget page) => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));

    final tiles = [
      _MetricTile(
        icon: Icons.wb_sunny_rounded,
        color: Brand.light,
        label: tr('Lumière du jour'),
        value: '${m.outdoorMinutes}',
        unit: tr('/ {0} min', [DailyMetrics.outdoorGoalMinutes]),
        fraction: m.outdoorMinutes / DailyMetrics.outdoorGoalMinutes,
        onTap: () => open(const LightBankScreen()),
      ),
      _MetricTile(
        icon: Icons.straighten_rounded,
        color: Brand.distance,
        label: tr('Distance de lecture'),
        value: m.avgDistanceCm == null ? '–' : '${m.avgDistanceCm!.round()}',
        unit: m.avgDistanceCm == null ? tr('à mesurer') : 'cm',
        fraction: m.avgDistanceCm == null ? 0.0 : (m.avgDistanceCm! - 20) / 20,
        onTap: () => open(const DistanceScreen()),
      ),
      _MetricTile(
        icon: Icons.timer_rounded,
        color: Brand.pause,
        label: tr('Pauses 20-20-20'),
        value: '${m.pausesDone}',
        unit: '/ ${m.pausesTarget}',
        fraction: m.pausesTarget == 0 ? 0.0 : m.pausesDone / m.pausesTarget,
        onTap: () => open(const PauseScreen()),
      ),
      _MetricTile(
        icon: Icons.bedtime_rounded,
        color: Brand.nightUse,
        label: tr('Écran après 22 h'),
        value: '${m.nightScreenMinutes}',
        unit: 'min',
        // Jauge inversée : pleine quand l'usage nocturne est nul.
        fraction: m.screenMinutes == 0 ? 0.0 : 1 - m.nightScreenMinutes / 60,
        onTap: () => open(const NightUsageScreen()),
      ),
    ];

    return LayoutBuilder(
      builder: (context, c) {
        final w = (c.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [for (final t in tiles) SizedBox(width: w, child: t)],
        );
      },
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.unit,
    required this.fraction,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String unit;
  final double fraction;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconBadge(icon: icon, color: color, size: 38),
              const SizedBox(height: 12),
              Text(label,
                  style: text.labelMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(value,
                      style: text.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(unit,
                        style: text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: fraction.clamp(0.0, 1.0).toDouble(),
                  minHeight: 6,
                  color: color,
                  backgroundColor: color.withValues(alpha: 0.15),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- conseils

class _ConsultBanner extends StatelessWidget {
  const _ConsultBanner();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      color: Brand.coral.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const IconBadge(icon: Icons.medical_services_rounded, color: Brand.coral, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('Un contrôle de la vue est conseillé'), style: text.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    tr('D’après votre passeport, un bilan chez un ophtalmologiste ou un optométriste serait utile.'),
                    style: text.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Un conseil différent chaque jour.
class _TipCard extends StatelessWidget {
  const _TipCard();

  static List<String> _tips() => [
        tr('Deux heures dehors par jour, même à l’ombre, aident à protéger les yeux des enfants et des ados.'),
        tr('Toutes les 20 minutes, regarde à 6 mètres pendant 20 secondes.'),
        tr('Tiens ton téléphone à environ 40 cm, à peu près la distance du coude au bout des doigts.'),
        tr('Le soir, garde une lampe allumée : l’écran dans le noir fatigue les yeux.'),
        tr('Pour lire, vise 500 lux : une lampe de bureau en plus du plafonnier.'),
        tr('Un contrôle de la vue tous les ans ou deux, surtout si tes parents sont myopes.'),
        tr('Une récréation ou une marche dehors compte aussi : chaque minute de lumière s’ajoute.'),
        tr('Cligner des yeux plus souvent devant l’écran limite la sécheresse oculaire.'),
      ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tips = _tips();
    final dayOfYear = DateTime.now().difference(DateTime(DateTime.now().year)).inDays;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const IconBadge(icon: Icons.lightbulb_rounded, color: Brand.sun, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr('Le conseil du jour'), style: text.titleSmall),
                  const SizedBox(height: 4),
                  Text(tips[dayOfYear % tips.length], style: text.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
