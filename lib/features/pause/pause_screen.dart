import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/brand.dart';
import '../../services/face_tracker.dart';
import '../../state/providers.dart';
import '../../l10n/tr.dart';

/// Pause 20-20-20 guidée : 20 secondes à regarder au loin.
/// Avec la caméra, le temps ne s'écoule que si l'on ne regarde pas l'écran.
///
/// Règle 20-20-20 : toutes les 20 minutes, regarder à 6 m (20 pieds)
/// pendant 20 secondes, pour relâcher l'accommodation. Une pause terminée
/// ajoute +1 aux pauses du jour (metricsRepository). Sans caméra ou sans
/// autorisation, la pause fonctionne en simple minuteur.
class PauseScreen extends ConsumerStatefulWidget {
  const PauseScreen({super.key});

  @override
  ConsumerState<PauseScreen> createState() => _PauseScreenState();
}

class _PauseScreenState extends ConsumerState<PauseScreen> {
  static const _duration = 20;
  Timer? _timer;
  int _left = _duration;
  bool _running = false;
  bool _done = false;

  bool _verify = true;
  FaceTracker? _tracker;
  StreamSubscription<FaceSample>? _sub;
  DateTime _lastLookAt = DateTime(2000);
  bool _lookingAtScreen = false;
  String? _cameraError;

  Future<bool> _startCamera() async {
    if (_tracker != null) return true;
    final t = FaceTracker();
    try {
      await t.start();
      _tracker = t;
      _sub = t.samples.listen((s) {
        if (s.faceFound && s.facingScreen) _lastLookAt = DateTime.now();
      });
      return true;
    } catch (e) {
      await t.dispose();
      if (mounted) {
        setState(() {
          _verify = false;
          _cameraError = tr('Caméra indisponible : pause non vérifiée.');
        });
      }
      return false;
    }
  }

  Future<void> _stopCamera() async {
    await _sub?.cancel();
    _sub = null;
    final t = _tracker;
    _tracker = null;
    await t?.dispose();
  }

  Future<void> _start() async {
    if (_verify) await _startCamera();
    if (!mounted) return;
    setState(() {
      _running = true;
      _done = false;
      _left = _duration;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      // Regard vers l'écran dans la dernière seconde : le temps est suspendu.
      final looking = _verify &&
          _tracker != null &&
          DateTime.now().difference(_lastLookAt) < const Duration(milliseconds: 2500);
      if (looking) {
        setState(() => _lookingAtScreen = true);
        return;
      }
      if (_left <= 1) {
        t.cancel();
        _finish();
      } else {
        setState(() {
          _lookingAtScreen = false;
          _left--;
        });
      }
    });
  }

  Future<void> _finish() async {
    final verified = _verify && _tracker != null;
    setState(() {
      _left = 0;
      _running = false;
      _done = true;
      _lookingAtScreen = false;
    });
    await _stopCamera();
    final repo = await ref.read(metricsRepositoryProvider.future);
    await repo.update(
      DateTime.now(),
      (m) => m.copyWith(pausesDone: m.pausesDone + 1),
    );
    ref.read(metricsVersionProvider.notifier).state++;
    if (mounted && verified) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(tr('Pause vérifiée par la caméra'))),
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _sub?.cancel();
    _tracker?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final today = ref.watch(todayMetricsProvider).valueOrNull;

    final status = _done
        ? tr('Bravo, pause comptée !')
        : !_running
            ? tr('Prêt ?')
            : _lookingAtScreen
                ? tr('Tu regardes l’écran : lève les yeux au loin')
                : tr('Regarde au loin…');

    return Scaffold(
      appBar: AppBar(title: Text(tr('Pause 20-20-20'))),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('Toutes les 20 minutes d’écran ou de lecture, regarde un point situé à au moins 6 mètres pendant 20 secondes : une fenêtre, le bout d’un couloir. Cligne des yeux normalement.'),
              style: text.bodyLarge,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('Vérifier avec la caméra')),
              subtitle: Text(_cameraError ??
                  tr('Le temps ne compte que si tu ne regardes pas l’écran.')),
              value: _verify,
              onChanged: _running ? null : (v) => setState(() => _verify = v),
            ),
            const Spacer(),
            Center(
              child: SizedBox(
                width: 200,
                height: 200,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: _running || _done ? 1 - _left / _duration : 0.0,
                      strokeWidth: 12,
                      strokeCap: StrokeCap.round,
                      color: Brand.pause,
                      backgroundColor: Brand.pause.withValues(alpha: 0.15),
                    ),
                    Center(
                      child: _done
                          ? const Icon(Icons.check_circle, size: 72)
                          : Text('$_left', style: text.displayLarge),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              status,
              textAlign: TextAlign.center,
              style: text.titleLarge?.copyWith(
                color: _lookingAtScreen ? Theme.of(context).colorScheme.error : null,
              ),
            ),
            const Spacer(),
            if (today != null)
              Text(
                tr('Aujourd’hui : {0} / {1} pauses', [today.pausesDone, today.pausesTarget]),
                textAlign: TextAlign.center,
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              icon: Icon(_done ? Icons.replay : Icons.play_arrow),
              label: Text(_done ? tr('Recommencer') : tr('Commencer la pause')),
              onPressed: _running ? null : _start,
            ),
          ],
        ),
      ),
    );
  }
}
