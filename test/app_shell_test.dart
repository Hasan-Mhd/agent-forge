import 'package:agent_forge/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  testWidgets('boots to Roadmap with 5 tabs and every tab renders', (tester) async {
    await pumpFullApp(tester);
    for (final label in ['Roadmap', 'Labs', 'Projects', 'Interview', 'Resources']) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    expect(find.text('Zero → Hero'), findsOneWidget);
    expect(find.text('START HERE'), findsOneWidget);

    final headers = {
      'Labs': 'Labs',
      'Projects': 'Portfolio',
      'Interview': 'Interview Prep',
      'Resources': 'Resources',
    };
    for (final MapEntry(key: tab, value: header) in headers.entries) {
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)));
      await tester.pumpAndSettle();
      expect(find.text(header), findsWidgets, reason: tab);
      expect(tester.takeException(), isNull, reason: tab);
    }
  });

  testWidgets('settings: theme switches dark → light', (tester) async {
    await pumpFullApp(tester);
    BuildContext ctx() => tester.element(find.byType(Scaffold).last);
    expect(Theme.of(ctx()).brightness, Brightness.dark);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(Theme.of(ctx()).brightness, Brightness.light);
  });

  testWidgets('no overflow on a narrow 320 dp phone', (tester) async {
    await pumpFullApp(tester, size: const Size(320, 640));
    expect(tester.takeException(), isNull);
    for (final tab in ['Labs', 'Projects', 'Interview', 'Resources']) {
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(tab)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: tab);
    }
  });
}
