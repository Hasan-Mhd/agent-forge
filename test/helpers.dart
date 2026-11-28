import 'package:agent_forge/app.dart';
import 'package:agent_forge/core/ai/byok.dart';
import 'package:agent_forge/core/state/providers.dart';
import 'package:agent_forge/core/theme/app_theme.dart';
import 'package:agent_forge/data/persistence/key_value_store.dart';
import 'package:agent_forge/data/persistence/progress_repository.dart';
import 'package:agent_forge/data/persistence/settings_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The vertical (main) scrollable of the current screen. Lessons also contain
/// horizontal scrollables for code, so `find.byType(Scrollable).first` is
/// not reliable.
final mainScrollable = find
    .byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down)
    .first;

void setViewSize(WidgetTester tester, Size size) {
  tester.view
    ..physicalSize = size * 3
    ..devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

Future<List<Override>> testOverrides({MemoryKeyValueStore? store, int? day, bool onboarded = true}) async {
  GoogleFonts.config.allowRuntimeFetching = false;
  SharedPreferences.setMockInitialValues({if (onboarded) 'onboarded': true});
  final prefs = await SharedPreferences.getInstance();
  return [
    progressRepositoryProvider.overrideWithValue(ProgressRepository(store ?? MemoryKeyValueStore())),
    settingsRepositoryProvider.overrideWithValue(SettingsRepository(prefs)),
    if (day != null) todayProvider.overrideWithValue(() => day),
    secretStoreProvider.overrideWithValue(MemorySecretStore()),
  ];
}

/// Pumps the full app (router, shell, theme).
Future<void> pumpFullApp(
  WidgetTester tester, {
  Size size = const Size(390, 844),
  MemoryKeyValueStore? store,
  bool onboarded = true,
  List<Override> extra = const [],
}) async {
  setViewSize(tester, size);
  await tester.pumpWidget(ProviderScope(
    overrides: [...await testOverrides(store: store, onboarded: onboarded), ...extra],
    child: const AgentForgeApp(),
  ));
  await tester.pumpAndSettle();
}

/// Pumps a single screen inside a themed MaterialApp (no router).
Future<void> pumpScreen(
  WidgetTester tester,
  Widget screen, {
  Size size = const Size(390, 844),
  bool dark = true,
  MemoryKeyValueStore? store,
  bool onboarded = true,
  List<Override> extra = const [],
  double textScale = 1.0,
}) async {
  setViewSize(tester, size);
  await tester.pumpWidget(ProviderScope(
    key: UniqueKey(), // fresh scope per screen: overrides may differ
    overrides: [...await testOverrides(store: store, onboarded: onboarded), ...extra],
    child: MaterialApp(
      theme: dark ? AppTheme.dark() : AppTheme.light(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: screen,
    ),
  ));
  await tester.pumpAndSettle();
}

/// Scrolls the main list until [finder] is built and hit-testable. Drags from
/// the list's left padding so the gesture never lands on a nested scrollable
/// (multi-line text fields, horizontal code blocks).
Future<void> reveal(WidgetTester tester, Finder finder, {double step = 400}) async {
  final box = tester.getRect(mainScrollable);
  final start = Offset(box.left + 6, box.center.dy);
  for (var i = 0; i < 400; i++) {
    if (finder.hitTestable().evaluate().isNotEmpty) break;
    await tester.dragFrom(start, Offset(0, -step));
    await tester.pumpAndSettle();
  }
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
}