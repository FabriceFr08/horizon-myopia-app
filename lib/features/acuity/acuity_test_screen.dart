import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../domain/acuity.dart';
import '../../services/face_tracker.dart';
import '../../state/providers.dart';
import '../common/choice_group.dart';
import 'acuity_common.dart';
import '../../l10n/tr.dart';

enum _Phase { setup, placing, coverEye, testing, result }

enum _Mode { voice, helper }

/// Déroulement du test : préparation, mise en place à 3 m (vérifiée par la
/// caméra si possible), œil droit puis œil gauche, résultat.
class AcuityTestScreen extends ConsumerStatefulWidget {
  const AcuityTestScreen({super.key});

  @override
  ConsumerState<AcuityTestScreen> createState() => _AcuityTestScreenState();
}

class _AcuityTestScreenState extends ConsumerState<AcuityTestScreen> {
  _Phase _phase = _Phase.setup;
  _Mode _mode = _Mode.voice;

  // Mise en place
  static const _placingSeconds = 15;
  int _countdown = 0;
  Timer? _timer;
  FaceTracker? _tracker;
  StreamSubscription<FaceSample>? _faceSub;
  double? _distanceM;
  int _inRangeSamples = 0;
  bool _distanceVerified = false;

  // Test
  bool _rightEye = true; // on commence par l'œil droit
  AcuityStaircase _stair = AcuityStaircase();
  double? _rightResult;
  double? _leftResult;
  String _heard = '';
  bool _showFeedback = false;

  // Voix
  final _speech = SpeechToText();
  bool _speechReady = false;
  bool _listening = false;
  bool _restarting = false;
  String? _localeId;
  int _trial = 0;
  int _timeouts = 0;

  @override
  void dispose() {
    _timer?.cancel();
    _faceSub?.cancel();
    _tracker?.dispose();
    _speech.cancel();
    super.dispose();
  }

  // ---------------------------------------------------------------- étapes

  Future<void> _beginPlacing() async {
    if (_mode == _Mode.voice) {
      _speechReady = await _speech.initialize(
        onStatus: _onSpeechStatus,
        onError: (_) => _onSpeechTimeout(),
      );
      if (_speechReady) {
        try {
          final want = currentLanguage == AppLanguage.en ? 'en' : 'fr';
          final locales = await _speech.locales();
          _localeId = locales
              .where((l) => l.localeId.toLowerCase().startsWith(want))
              .map((l) => l.localeId)
              .firstOrNull;
        } catch (_) {}
      }
      if (!_speechReady && mounted) {
        setState(() => _mode = _Mode.helper);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr('Reconnaissance vocale indisponible : une autre personne devra appuyer sur les flèches.')),
        ));
      }
    }
    if (!mounted) return;
    setState(() {
      _phase = _Phase.placing;
      _countdown = _placingSeconds;
    });

    // Vérification de la distance par la caméra (si le visage est détecté).
    final tracker = FaceTracker(highResolution: true);
    try {
      await tracker.start();
      _tracker = tracker;
      _faceSub = tracker.samples.listen((s) {
        final cal = ref.read(distanceCalibrationProvider).valueOrNull ?? 1;
        final raw = s.rawDistanceCm;
        final m = raw == null ? null : raw * cal / 100;
        if (m != null && m >= 2.7 && m <= 3.3) {
          _inRangeSamples++;
          if (_inRangeSamples >= 3) _distanceVerified = true;
        } else {
          _inRangeSamples = 0;
        }
        if (mounted) setState(() => _distanceM = m);
      });
    } catch (_) {
      await tracker.dispose();
    }

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_countdown <= 1) {
        t.cancel();
        _stopTracker();
        _coverEye();
      } else {
        setState(() => _countdown--);
      }
    });
  }

  Future<void> _stopTracker() async {
    await _faceSub?.cancel();
    _faceSub = null;
    final t = _tracker;
    _tracker = null;
    await t?.dispose();
  }

  void _coverEye() {
    setState(() {
      _phase = _Phase.coverEye;
      _countdown = 6;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_countdown <= 1) {
        t.cancel();
        _startEye();
      } else {
        setState(() => _countdown--);
      }
    });
  }

  void _startEye() {
    setState(() {
      _stair = AcuityStaircase();
      _phase = _Phase.testing;
      _heard = '';
    });
    _listen();
  }

  void _answer(EDirection? d) {
    if (_phase != _Phase.testing) return;
    _trial++;
    _timeouts = 0;
    _stair.answer(d);
    if (_stair.finished) {
      _speech.cancel();
      if (_rightEye) {
        _rightResult = _stair.resultLogMar;
        _rightEye = false;
        _coverEye();
      } else {
        _leftResult = _stair.resultLogMar;
        _saveResult();
      }
      return;
    }
    // Bref flash pour signaler que la réponse est prise en compte.
    setState(() => _showFeedback = true);
    Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      setState(() => _showFeedback = false);
      _listen();
    });
  }

  Future<void> _saveResult() async {
    final result = AcuityResult(
      takenAt: DateTime.now(),
      rightLogMar: _rightResult!,
      leftLogMar: _leftResult!,
      mode: _mode == _Mode.voice ? 'voix' : 'aide',
      distanceVerified: _distanceVerified,
    );
    final repo = await ref.read(acuityRepositoryProvider.future);
    await repo.add(result);
    ref.invalidate(acuityHistoryProvider);
    if (mounted) setState(() => _phase = _Phase.result);
  }

  // ------------------------------------------------------------------ voix

  Future<void> _listen() async {
    if (_mode != _Mode.voice || !_speechReady || _phase != _Phase.testing) {
      return;
    }
    final trial = _trial;
    _restarting = true;
    try {
      await _speech.cancel();
      // Android refuse une nouvelle écoute lancée trop vite après l'arrêt.
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (trial != _trial || _phase != _Phase.testing || !mounted) return;
      await _speech.listen(
      listenOptions: SpeechListenOptions(
        localeId: _localeId,
        listenFor: const Duration(seconds: 8),
        pauseFor: const Duration(seconds: 3),
        partialResults: true,
        cancelOnError: true,
      ),
      onResult: (SpeechRecognitionResult r) {
        if (trial != _trial || !mounted) return;
        final words = r.recognizedWords.toLowerCase();
        setState(() => _heard = words);
        final d = parseDirection(words);
        if (d != null) {
          _answer(d);
        } else if (isDontKnowAnswer(words)) {
          _answer(null);
        }
      },
    );
    } catch (_) {
      // Écoute impossible : le délai d'attente relancera.
    } finally {
      _restarting = false;
    }
  }

  void _onSpeechStatus(String status) {
    final listening = status == 'listening';
    if (listening != _listening && mounted) setState(() => _listening = listening);
    if (status == 'done' || status == 'notListening') _onSpeechTimeout();
  }

  /// Rien de compris : on réécoute ; au 3e silence, on compte « non vu ».
  void _onSpeechTimeout() {
    if (_phase != _Phase.testing || _showFeedback || _restarting || !mounted) {
      return;
    }
    final trial = _trial;
    Timer(const Duration(milliseconds: 300), () {
      if (trial != _trial ||
          _phase != _Phase.testing ||
          _restarting ||
          _speech.isListening) {
        return;
      }
      _timeouts++;
      if (_timeouts >= 3) {
        _answer(null);
      } else {
        _listen();
      }
    });
  }

  // ------------------------------------------------------------- affichage

  @override
  Widget build(BuildContext context) {
    return switch (_phase) {
      _Phase.setup => _buildSetup(context),
      _Phase.placing => _buildPlacing(context),
      _Phase.coverEye => _buildCoverEye(context),
      _Phase.testing => _buildTesting(context),
      _Phase.result => _buildResult(context),
    };
  }

  Widget _buildSetup(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final calibrated = ref.watch(screenPxPerMmProvider).valueOrNull != null;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Préparer le test'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (!calibrated)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: ListTile(
                leading: Icon(Icons.warning_amber),
                title: Text(tr('Écran non calibré')),
                subtitle: Text(tr('La taille des « E » est estimée. Calibre l’écran avec une carte pour un résultat plus fiable.')),
              ),
            ),
          Text(tr('Avant de commencer'), style: text.titleMedium),
          const SizedBox(height: 8),
          Text(
            tr('• Pose le téléphone debout, écran vers toi, à hauteur des yeux (contre des livres par exemple).\n• Monte la luminosité de l’écran ; la pièce doit être bien éclairée.\n• Si tu portes des lunettes ou des lentilles pour voir de loin, garde-les.\n• Repère un endroit à 3 mètres de l’écran (environ 4 grands pas).'),
          ),
          const SizedBox(height: 20),
          ChoiceGroup<_Mode>(
            title: tr('Comment répondre ?'),
            helper: tr('Dis la direction des branches du « E » : « en haut », « en bas », « à gauche », « à droite ».'),
            options: {
              _Mode.voice: tr('À voix haute'),
              _Mode.helper: tr('Une autre personne appuie'),
            },
            value: _mode,
            onChanged: (m) => setState(() => _mode = m),
          ),
          FilledButton(
            onPressed: _beginPlacing,
            child: Text(tr('Je suis prêt(e)')),
          ),
        ],
      ),
    );
  }

  Widget _buildPlacing(BuildContext context) {
    final d = _distanceM;
    final distanceText = _distanceVerified
        ? tr('Distance vérifiée : 3 m')
        : d == null
            ? tr('Visage non détecté : place-toi à 3 m')
            : tr('Distance estimée : {0} m', [d.toStringAsFixed(1).replaceAll('.', ',')]);
    return _BigMessage(
      title: tr('Recule à 3 mètres'),
      subtitle: tr('{0}\nLe test commence dans {1} s', [distanceText, _countdown]),
    );
  }

  Widget _buildCoverEye(BuildContext context) => _BigMessage(
        title: _rightEye
            ? tr('Couvre ton œil GAUCHE avec la main')
            : tr('Couvre maintenant ton œil DROIT'),
        subtitle: _rightEye ? tr('On teste l’œil droit. Début dans {0} s', [_countdown]) : tr('On teste l’œil gauche. Début dans {0} s', [_countdown]),
      );

  Widget _buildTesting(BuildContext context) {
    final heightMm = optotypeHeightMm(_stair.currentLogMar);
    final size = heightMm * logicalPxPerMm(ref, context);
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: _showFeedback
                  ? const SizedBox.shrink()
                  : OptotypeE(direction: _stair.current, size: size),
            ),
            Positioned(
              top: 8,
              left: 8,
              right: 8,
              child: Text(
                _rightEye ? tr('Œil droit') : tr('Œil gauche'),
                style: const TextStyle(color: Colors.black54, fontSize: 14),
              ),
            ),
            if (_mode == _Mode.helper) _helperPad(),
            if (_mode == _Mode.voice)
              Positioned(
                bottom: 56,
                left: 0,
                right: 0,
                child: Column(
                  children: [
                    Icon(
                      _listening ? Icons.mic_rounded : Icons.mic_none_rounded,
                      size: 44,
                      color: _listening ? Colors.green.shade600 : Colors.black26,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _heard.isEmpty
                          ? (_listening ? tr('J’écoute…') : '')
                          : '« $_heard »',
                      style: const TextStyle(color: Colors.black87, fontSize: 22),
                    ),
                  ],
                ),
              ),
            if (_mode == _Mode.voice)
              Positioned(
                bottom: 8,
                right: 8,
                child: TextButton(
                  onPressed: () => _answer(null),
                  child: Text(tr('Je ne vois pas')),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Flèches pour la personne qui aide (en bas de l'écran, loin du « E »).
  Widget _helperPad() {
    Widget b(IconData icon, EDirection? d) => IconButton.filledTonal(
          iconSize: 28,
          icon: Icon(icon),
          onPressed: () => _answer(d),
        );
    return Positioned(
      bottom: 12,
      left: 0,
      right: 0,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          b(Icons.arrow_back, EDirection.left),
          b(Icons.arrow_upward, EDirection.up),
          b(Icons.close, null),
          b(Icons.arrow_downward, EDirection.down),
          b(Icons.arrow_forward, EDirection.right),
        ],
      ),
    );
  }

  Widget _buildResult(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final r = _rightResult!;
    final l = _leftResult!;
    final consult = acuitySuggestsConsultation(r, l);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Résultat'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _resultLine(context, tr('Œil droit'), r),
          _resultLine(context, tr('Œil gauche'), l),
          const SizedBox(height: 16),
          Card(
            color: consult
                ? Theme.of(context).colorScheme.errorContainer
                : Theme.of(context).colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                consult
                    ? tr('Ce résultat justifie de prendre rendez-vous avec un professionnel de la vision (ophtalmologiste ou optométriste). Ce n’est pas un diagnostic : beaucoup de causes simples peuvent l’expliquer.')
                    : tr('Résultat dans la norme pour ce dépistage. Continue les bonnes habitudes et refais le test régulièrement.'),
              ),
            ),
          ),
          if (!_distanceVerified) ...[
            const SizedBox(height: 8),
            Text(
              tr('La distance de 3 m n’a pas pu être vérifiée par la caméra : le résultat dépend de ta mise en place.'),
              style: text.bodySmall,
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(tr('Terminer')),
          ),
        ],
      ),
    );
  }

  Widget _resultLine(BuildContext context, String eye, double logMar) {
    final text = Theme.of(context).textTheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(eye, style: text.titleMedium),
      subtitle: Text('logMAR ${logMar.toStringAsFixed(1).replaceAll('.', ',')}'),
      trailing: Text(acuityLabel(logMar), style: text.headlineSmall),
    );
  }
}

/// Grand texte lisible de loin.
class _BigMessage extends StatelessWidget {
  const _BigMessage({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 34, fontWeight: FontWeight.bold, color: Colors.black)),
                  const SizedBox(height: 24),
                  Text(subtitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 22, color: Colors.black87)),
                ],
              ),
            ),
          ),
        ),
      );
}
