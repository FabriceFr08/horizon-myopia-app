import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

/// Point d'entrée. ProviderScope rend disponibles les « providers »
/// Riverpod (lib/state/) qui partagent l'état entre les écrans.
void main() {
  // Nécessaire avant d'utiliser des plugins (base SQLite, canaux natifs)
  // au démarrage.
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: HorizonApp()));
}
