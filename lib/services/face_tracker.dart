import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';

import '../platform/native_bridge.dart';

/// Ce que la caméra avant voit à un instant donné.
class FaceSample {
  const FaceSample({
    required this.faceFound,
    required this.facingScreen,
    this.rawDistanceCm,
  });

  static const none = FaceSample(faceFound: false, facingScreen: false);

  final bool faceFound;

  /// Visage tourné vers l'écran (la personne regarde le téléphone).
  final bool facingScreen;

  /// Distance yeux-écran estimée, avant calibration.
  final double? rawDistanceCm;
}

/// Suivi du visage par la caméra avant, entièrement sur le téléphone.
///
/// Méthode : une photo silencieuse environ chaque seconde, analysée par la
/// détection de visage puis effacée aussitôt. Contrairement à l'analyse du
/// flux vidéo, elle fonctionne sur tous les téléphones : la détection gère
/// elle-même le format et l'orientation des photos. Aucune image n'est
/// conservée ni envoyée.
///
/// La distance est estimée à partir de l'écart entre les deux yeux
/// (62 mm en moyenne) et de la focale de la caméra ; une calibration
/// à 40 cm corrige les écarts propres à chaque personne et téléphone.
class FaceTracker {
  FaceTracker({this.highResolution = false});

  /// Plus de détails pour détecter un visage de loin (test d'acuité).
  final bool highResolution;

  static const double averageEyeGapMm = 62;

  CameraController? _controller;
  CameraController? get controller => _controller;

  final _detector = FaceDetector(
    options: FaceDetectorOptions(
      enableLandmarks: true,
      performanceMode: FaceDetectorMode.accurate,
      minFaceSize: 0.03,
    ),
  );
  final _samples = StreamController<FaceSample>.broadcast();
  Stream<FaceSample> get samples => _samples.stream;

  bool _closed = false;
  CameraOptics? _optics;

  // Diagnostic, affiché quand aucun visage n'est trouvé.
  int framesAnalysed = 0;
  int framesWithFace = 0;
  String lastSize = '';
  String? lastError;

  /// Résumé technique pour comprendre un échec de détection.
  String get diagnostic => '$framesAnalysed / $framesWithFace · $lastSize'
      '${lastError == null ? '' : ' · $lastError'}';

  Future<void> start() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) throw StateError('Aucune caméra disponible');
    final front = cameras.firstWhere(
      (c) => c.lensDirection == CameraLensDirection.front,
      orElse: () => cameras.first,
    );
    _optics = await NativeBridge.frontCameraOptics();

    final c = CameraController(
      front,
      highResolution ? ResolutionPreset.veryHigh : ResolutionPreset.high,
      enableAudio: false,
    );
    await c.initialize();
    if (_closed) {
      await c.dispose();
      return;
    }
    try {
      await c.setFlashMode(FlashMode.off);
    } catch (_) {}
    _controller = c;
    unawaited(_loop());
  }

  Future<void> _loop() async {
    while (!_closed) {
      final c = _controller;
      if (c == null || !c.value.isInitialized) break;
      String? path;
      try {
        if (c.value.isTakingPicture) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          continue;
        }
        final file = await c.takePicture().timeout(const Duration(seconds: 6));
        path = file.path;
        if (_closed) break;
        final bytes = await File(path).readAsBytes();
        final longSide = _jpegLongSide(bytes);
        final faces = await _detector
            .processImage(InputImage.fromFilePath(path))
            .timeout(const Duration(seconds: 6));
        if (_closed) break;
        framesAnalysed++;
        if (faces.isNotEmpty) framesWithFace++;
        lastError = null;
        _samples.add(_analyse(faces, longSide));
      } catch (e) {
        lastError = '$e';
        await Future<void>.delayed(const Duration(milliseconds: 500));
      } finally {
        if (path != null) {
          try {
            await File(path).delete();
          } catch (_) {}
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
  }

  /// Plus grand côté de la photo, lu dans l'en-tête JPEG (sans la décoder).
  double? _jpegLongSide(Uint8List b) {
    var i = 2;
    while (i + 9 < b.length) {
      if (b[i] != 0xFF) {
        i++;
        continue;
      }
      final marker = b[i + 1];
      final len = (b[i + 2] << 8) | b[i + 3];
      final isSof = marker >= 0xC0 &&
          marker <= 0xCF &&
          marker != 0xC4 &&
          marker != 0xC8 &&
          marker != 0xCC;
      if (isSof) {
        final h = (b[i + 5] << 8) | b[i + 6];
        final w = (b[i + 7] << 8) | b[i + 8];
        lastSize = '${w}x$h';
        return max(w, h).toDouble();
      }
      i += 2 + len;
    }
    return null;
  }

  FaceSample _analyse(List<Face> faces, double? longSidePx) {
    if (faces.isEmpty) return FaceSample.none;
    // Le plus grand visage : la personne la plus proche.
    faces.sort((a, b) => (b.boundingBox.width * b.boundingBox.height)
        .compareTo(a.boundingBox.width * a.boundingBox.height));
    final face = faces.first;

    final yaw = face.headEulerAngleY ?? 0;
    final pitch = face.headEulerAngleX ?? 0;
    final facing = yaw.abs() < 20 && pitch.abs() < 20;

    // Centre des yeux ; à défaut, estimation à partir du cadre du visage
    // (l'écart entre les yeux vaut environ 43 % de sa largeur).
    final left = face.landmarks[FaceLandmarkType.leftEye]?.position;
    final right = face.landmarks[FaceLandmarkType.rightEye]?.position;
    double gapPx;
    if (left != null && right != null) {
      gapPx = sqrt(pow(left.x - right.x, 2) + pow(left.y - right.y, 2)).toDouble();
    } else {
      gapPx = face.boundingBox.width * 0.43;
    }

    double? distance;
    if (gapPx > 2 && longSidePx != null) {
      final optics = _optics;
      // Sans données optiques : champ de vision typique d'une caméra avant.
      final focalPx = optics == null
          ? 0.8 * longSidePx
          : optics.focalMm / optics.sensorLongSideMm * longSidePx;
      distance = focalPx * averageEyeGapMm / gapPx / 10;
    }
    return FaceSample(
      faceFound: true,
      facingScreen: facing,
      rawDistanceCm: distance,
    );
  }

  Future<void> dispose() async {
    _closed = true;
    final c = _controller;
    _controller = null;
    try {
      // Laisse la photo en cours se terminer avant de fermer la caméra.
      var wait = 0;
      while (c != null && c.value.isTakingPicture && wait++ < 20) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      await c?.dispose();
    } catch (_) {}
    await _detector.close();
    await _samples.close();
  }
}
