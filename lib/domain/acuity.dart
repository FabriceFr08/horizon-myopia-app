import 'dart:math';
import '../l10n/tr.dart';

// Test d'acuité visuelle de loin : « E » de Snellen orienté, à 3 mètres.
// C'est un dépistage, pas un examen médical.

enum EDirection { up, down, left, right }

/// Distance de test, en millimètres.
const double acuityTestDistanceMm = 3000;

/// Hauteur du « E » (en mm) correspondant à un logMAR donné à [distanceMm].
/// Au logMAR 0 (10/10), la lettre entière sous-tend 5 minutes d'arc.
double optotypeHeightMm(double logMar, {double distanceMm = acuityTestDistanceMm}) {
  final arcMinutes = 5 * pow(10, logMar);
  return 2 * distanceMm * tan((arcMinutes / 60) * pi / 180 / 2);
}

/// Acuité décimale (1,0 = 10/10).
double decimalAcuity(double logMar) => pow(10, -logMar).toDouble();

/// Exemple : 0,3 → « 5/10 ».
String acuityLabel(double logMar) {
  if (logMar > 1.0) return tr('moins de 1/10');
  final tenths = (decimalAcuity(logMar) * 10).round();
  return '$tenths/10';
}

/// Mots reconnus pour chaque direction, en français et en anglais.
/// La reconnaissance vocale transcrit souvent mal les mots très courts :
/// « haut » devient « oh » ou « eau », « bas » devient « ba » ou « bah ».
const _directionWords = <EDirection, Set<String>>{
  EDirection.up: {
    'haut', 'haute', 'oh', 'o', 'eau', 'au', 'ho', 'hot', 'haus', 'monte',
    'up', 'top', 'op', 'upper',
  },
  EDirection.down: {
    'bas', 'basse', 'ba', 'bah', 'bat', 'bass', 'descend', 'descends',
    'down', 'dawn', 'done', 'bottom',
  },
  EDirection.left: {'gauche', 'goche', 'gosh', 'gauches', 'left', 'lift'},
  EDirection.right: {
    'droite', 'droit', 'droites', 'droits', 'adroite', 'right', 'write', 'rite', 'ride',
  },
};

List<String> _words(String speech) {
  var s = speech.toLowerCase();
  const accents = {
    'à': 'a', 'â': 'a', 'é': 'e', 'è': 'e', 'ê': 'e',
    'ô': 'o', 'û': 'u', 'ù': 'u', 'î': 'i',
  };
  accents.forEach((k, v) => s = s.replaceAll(k, v));
  return s.split(RegExp(r"[^a-z']+")).where((w) => w.isNotEmpty).toList();
}

/// Lit une réponse vocale (français ou anglais). Null si rien de reconnu.
/// Si plusieurs directions sont dites, la dernière l'emporte (correction).
EDirection? parseDirection(String speech) {
  if (isDontKnowAnswer(speech)) return null;
  EDirection? found;
  for (final w in _words(speech)) {
    for (final e in _directionWords.entries) {
      if (e.value.contains(w)) found = e.key;
    }
  }
  return found;
}

/// « Je ne vois pas » / « I can't see », en français ou en anglais.
bool isDontKnowAnswer(String speech) {
  final s = speech.toLowerCase();
  return s.contains('sais pas') ||
      s.contains('vois pas') ||
      s.contains('vois rien') ||
      s.contains('passe') ||
      s.contains("don't know") ||
      s.contains('dont know') ||
      s.contains("can't see") ||
      s.contains('cannot see') ||
      RegExp(r'\bpass\b').hasMatch(s);
}

/// Déroulement du test pour un œil : on descend de niveau en niveau
/// tant que l'on reconnaît au moins [toPass] « E » sur [perLevel].
class AcuityStaircase {
  AcuityStaircase({Random? random}) : _rnd = random ?? Random();

  static const levels = [1.0, 0.8, 0.6, 0.5, 0.4, 0.3, 0.2, 0.1, 0.0, -0.1];
  static const perLevel = 3;
  static const toPass = 2;

  final Random _rnd;
  int _level = 0;
  int _shown = 0;
  int _correct = 0;
  double? _lastPassed;
  bool _finished = false;
  late EDirection current = _next();

  bool get finished => _finished;
  double get currentLogMar => levels[_level];

  /// Meilleur niveau réussi ; 1,1 si même le plus gros « E » n'est pas lu.
  double get resultLogMar => _lastPassed ?? 1.1;

  EDirection _next() {
    final options = EDirection.values.where((d) => d != _previous).toList();
    final d = options[_rnd.nextInt(options.length)];
    _previous = d;
    return d;
  }

  EDirection? _previous;

  /// Enregistre la réponse ([answer] null = « je ne vois pas »).
  void answer(EDirection? answer) {
    if (_finished) return;
    _shown++;
    if (answer == current) _correct++;

    final remaining = perLevel - _shown;
    final passed = _correct >= toPass;
    final failed = _correct + remaining < toPass;

    if (passed || failed || remaining == 0) {
      if (passed) {
        _lastPassed = levels[_level];
        if (_level == levels.length - 1) {
          _finished = true;
          return;
        }
        _level++;
        _shown = 0;
        _correct = 0;
      } else {
        _finished = true;
        return;
      }
    }
    current = _next();
  }
}

/// Faut-il conseiller de consulter ?
/// Acuité inférieure à 7/10 sur un œil, ou deux lignes d'écart entre les yeux.
bool acuitySuggestsConsultation(double rightLogMar, double leftLogMar) =>
    rightLogMar > 0.15 ||
    leftLogMar > 0.15 ||
    (rightLogMar - leftLogMar).abs() >= 0.2;

class AcuityResult {
  const AcuityResult({
    this.id,
    required this.takenAt,
    required this.rightLogMar,
    required this.leftLogMar,
    required this.mode,
    required this.distanceVerified,
  });

  final int? id;
  final DateTime takenAt;
  final double rightLogMar;
  final double leftLogMar;

  /// « voix » ou « aide ».
  final String mode;

  /// La distance de 3 m a-t-elle été confirmée par la caméra ?
  final bool distanceVerified;

  Map<String, Object?> toRow() => {
        if (id != null) 'id': id,
        'taken_at': takenAt.toIso8601String(),
        'right_logmar': rightLogMar,
        'left_logmar': leftLogMar,
        'mode': mode,
        'distance_verified': distanceVerified ? 1 : 0,
      };

  factory AcuityResult.fromRow(Map<String, Object?> r) => AcuityResult(
        id: r['id'] as int?,
        takenAt: DateTime.parse(r['taken_at']! as String),
        rightLogMar: (r['right_logmar']! as num).toDouble(),
        leftLogMar: (r['left_logmar']! as num).toDouble(),
        mode: r['mode']! as String,
        distanceVerified: (r['distance_verified'] as int?) == 1,
      );
}
