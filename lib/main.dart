import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/state/providers.dart';
import 'data/persistence/key_value_store.dart';
import 'data/persistence/progress_repository.dart';
import 'data/persistence/settings_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Fonts are bundled in assets/google_fonts/; never hit the network for them.
  GoogleFonts.config.allowRuntimeFetching = false;

  if (!kIsWeb) {
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }

  final (store, prefs) = await (HiveKeyValueStore.open(), SharedPreferences.getInstance()).wait;

  runApp(
    ProviderScope(
      overrides: [
        progressRepositoryProvider.overrideWithValue(ProgressRepository(store)),
        settingsRepositoryProvider.overrideWithValue(SettingsRepository(prefs)),
      ],
      child: const AgentForgeApp(),
    ),
  );
}
