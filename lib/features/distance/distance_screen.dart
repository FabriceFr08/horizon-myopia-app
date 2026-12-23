import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/distance_log.dart';
import '../../services/face_tracker.dart';
import '../../state/providers.dart';
import '../../l10n/tr.dart';

/// Distance de lecture : la caméra avant estime la distance yeux-écran.
///
/// La mesure vient de FaceTracker (lib/services/face_tracker.dart) : une
/// photo silencieuse par seconde, analysée sur le téléphone puis effacée.
/// La valeur affichée est la moyenne des 3 dernières mesures, corrigée par
/// la calibration (distanceCalibrationProvider). Seuils : moins de 30 cm,
/// trop près (vibration) ; 40 cm ou plus, idéal. En fin de séance, la
/// distance moyenne est enregistrée dans les mesures du jour.
class DistanceScreen extends ConsumerStatefulWidget {
  const DistanceScreen({super.key});

  @override
  ConsumerState<DistanceScreen> createState() => _DistanceScreenState();
}

class _DistanceScreenState extends ConsumerState<DistanceScreen> {
  static const tooClose = 30.0;
  static const good = 40.0;

  final _tracker = FaceTracker();
  StreamSubscription<FaceSample>? _sub;
  String? _error;
  bool _ready = false;

  final _recent = <double>[]; // lissage sur ~1 s
  double? _distance;
  bool _wasTooClose = false;

  // Séance : une valeur par seconde.
  final _session = <double>[];
  Timer? _secondTicker;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      await _tracker.start();
      _sub = _tracker.samples.listen(_onSample);
      _secondTicker = Timer.periodic(const Duration(seconds: 1), (_) {
        final d = _distance;
        if (d != null) {
          _session.add(d);
        } else if (mounted) {
          setState(() {}); // rafraîchit le diagnostic
        }
      });
      if (mounted) setState(() => _ready = true);
    } on CameraException catch (e) {
      if (mounted) {
        setState(() => _error = e.code == 'CameraAccessDenied'
            ? tr('Horizon n’a pas accès à la caméra. Autorise-la dans les réglages Android.')
            : tr('Caméra indisponible ({0}).', [e.code]));
      }
    } catch (e) {
      if (mounted) setState(() => _error = tr('Caméra indisponible : {0}', [e]));
    }
  }

  void _onSample(FaceSample s) {
    final calibration = ref.read(distanceCalibrationProvider).valueOrNull ?? 1;
    final raw = s.rawDistanceCm;
    if (raw == null) {
      if (mounted) setState(() => _distance = null);
      _recent.clear();
      return;
    }
    _recent.add(raw * calibration);
    if (_recent.length > 3) _recent.removeAt(0);
    final avg = _recent.reduce((a, b) => a + b) / _recent.length;
    final close = avg < tooClose;
    if (close && !_wasTooClose) HapticFeedback.heavyImpact();
    _wasTooClose = close;
    if (mounted) setState(() => _distance = avg);
  }

  Future<void> _finish() async {
    _secondTicker?.cancel();
    if (_session.length >= 10) {
      final avg = _session.reduce((a, b) => a + b) / _session.length;
      final dayAvg = await addDistanceSession(
        settings: await ref.read(settingsRepositoryProvider.future),
        metrics: await ref.read(metricsRepositoryProvider.future),
        avgCm: avg,
        seconds: _session.length,
      );
      ref.read(metricsVersionProvider.notifier).state++;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr('Séance : {0} cm en moyenne (aujourd’hui : {1} cm)', [avg.round(), dayAvg.round()])),
        ));
      }
    }
    if (mounted) Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _secondTicker?.cancel();
    _sub?.cancel();
    _tracker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final calibrated = ref.watch(distanceCalibrationProvider).valueOrNull != null;
    final d = _distance;

    final String label;
    final Color color;
    if (d == null) {
      label = tr('Visage non détecté');
      color = scheme.outline;
    } else if (d < tooClose) {
      label = tr('Trop près : éloigne l’écran');
      color = scheme.error;
    } else if (d < good) {
      label = tr('Correct, encore un peu plus loin');
      color = Colors.orange;
    } else {
      label = tr('Bonne distance');
      color = Colors.green;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Distance de lecture')),
        actions: [
          IconButton(
            tooltip: tr('Calibrer'),
            icon: const Icon(Icons.tune),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DistanceCalibrationScreen()),
            ),
          ),
        ],
      ),
      body: _error != null
          ? Padding(padding: const EdgeInsets.all(24), child: Text(_error!))
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  tr('Tiens ton téléphone comme d’habitude pour lire. La caméra avant estime la distance entre tes yeux et l’écran. Les images sont analysées sur le téléphone puis oubliées.'),
                  style: text.bodyMedium,
                ),
                const SizedBox(height: 16),
                if (_ready && _tracker.controller != null)
                  Center(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 120,
                        height: 160,
                        child: FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox(
                            width: 300,
                            height: 400,
                            child: CameraPreview(_tracker.controller!),
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  const Center(child: CircularProgressIndicator()),
                const SizedBox(height: 24),
                Center(
                  child: Text(
                    d == null ? tr('– cm') : '${d.round()} cm',
                    style: text.displayLarge?.copyWith(color: color),
                  ),
                ),
                Center(child: Text(label, style: text.titleMedium?.copyWith(color: color))),
                if (d == null && _ready) ...[
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      tr('Place ton visage bien en face, dans une pièce éclairée.'),
                      textAlign: TextAlign.center,
                      style: text.bodySmall,
                    ),
                  ),
                  Center(
                    child: Text(
                      tr('Diagnostic : {0}', [_tracker.diagnostic]),
                      textAlign: TextAlign.center,
                      style: text.labelSmall?.copyWith(color: Theme.of(context).colorScheme.outline),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  tr('Repères : moins de 30 cm, c’est trop près. 40 cm ou plus, c’est l’idéal pour un téléphone.'),
                  style: text.bodySmall,
                ),
                if (!calibrated) ...[
                  const SizedBox(height: 12),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.straighten),
                      title: Text(tr('Mesure non calibrée')),
                      subtitle: Text(
                          tr('Calibre une fois avec une règle pour une mesure plus juste.')),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => const DistanceCalibrationScreen()),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _finish,
                  child: Text(_session.length >= 10
                      ? tr('Terminer et enregistrer ({0} s)', [_session.length])
                      : tr('Terminer')),
                ),
              ],
            ),
    );
  }
}

/// Calibration : la personne tient l'écran à 40 cm mesurés avec une règle.
class DistanceCalibrationScreen extends ConsumerStatefulWidget {
  const DistanceCalibrationScreen({super.key});

  @override
  ConsumerState<DistanceCalibrationScreen> createState() =>
      _DistanceCalibrationScreenState();
}

class _DistanceCalibrationScreenState
    extends ConsumerState<DistanceCalibrationScreen> {
  static const target = 40.0;
  final _tracker = FaceTracker();
  StreamSubscription<FaceSample>? _sub;
  final _raw = <double>[];
  bool _measuring = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tracker.start().then((_) {
      _sub = _tracker.samples.listen((s) {
        final r = s.rawDistanceCm;
        if (_measuring && r != null) {
          _raw.add(r);
          if (_raw.length >= 5) _done();
          if (mounted) setState(() {});
        }
      });
    }).catchError((Object e) {
      if (mounted) setState(() => _error = tr('Caméra indisponible : {0}', [e]));
    });
  }

  Future<void> _done() async {
    _measuring = false;
    final avg = _raw.reduce((a, b) => a + b) / _raw.length;
    await ref.read(distanceCalibrationProvider.notifier).set(target / avg);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(tr('Calibration enregistrée'))),
    );
    Navigator.of(context).pop();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _tracker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Calibrer la distance'))),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: _error != null
            ? Text(_error!)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    tr('1. Mesure 40 cm avec une règle ou un mètre ruban, entre tes yeux et l’écran.\n2. Tiens le téléphone à cette distance, droit devant toi.\n3. Regarde l’écran et appuie sur « Calibrer ». Ne bouge pas pendant 5 secondes.'),
                    style: text.bodyLarge,
                  ),
                  const Spacer(),
                  if (_measuring)
                    LinearProgressIndicator(value: _raw.length / 5),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _measuring
                        ? null
                        : () => setState(() {
                              _raw.clear();
                              _measuring = true;
                            }),
                    child: Text(tr('Calibrer')),
                  ),
                  TextButton(
                    onPressed: () async {
                      await ref.read(distanceCalibrationProvider.notifier).set(null);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    child: Text(tr('Revenir aux valeurs par défaut')),
                  ),
                ],
              ),
      ),
    );
  }
}
