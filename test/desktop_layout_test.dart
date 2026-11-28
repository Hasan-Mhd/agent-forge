// Web / desktop check: on wide windows the shell uses a navigation rail, tab
// pages lay out in grids and detail pages are centred at a reading width,
// all without overflow.
import 'package:agent_forge/core/router/app_router.dart';
import 'package:agent_forge/core/widgets/responsive.dart';
import 'package:agent_forge/features/interview/design_screens.dart';
import 'package:agent_forge/features/labs/lab_catalog.dart';
import 'package:agent_forge/features/lesson/lesson_screen.dart';
import 'package:agent_forge/features/projects/project_screen.dart';
import 'package:agent_forge/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

Future<void> _scrollToEnd(WidgetTester tester, String name) async {
  expect(tester.takeException(), isNull, reason: '$name (top)');
  final scrollables = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
  if (scrollables.evaluate().isEmpty) return;
  for (var i = 0; i < 40; i++) {
    final pos = tester.state<ScrollableState>(scrollables.first).position;
    if (pos.pixels >= pos.maxScrollExtent) break;
    pos.jumpTo((pos.pixels + 700).clamp(0, pos.maxScrollExtent));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: '$name (scroll $i)');
  }
}

void main() {
  for (final size in const [Size(1440, 900), Size(1024, 768), Size(860, 1000)]) {
    testWidgets('shell tabs at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      await pumpFullApp(tester, size: size);
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      for (final label in ['Roadmap', 'Labs', 'Projects', 'Interview', 'Resources']) {
        await tester.tap(find.descendant(of: find.byType(NavigationRail), matching: find.text(label)).first);
        await tester.pumpAndSettle();
        await _scrollToEnd(tester, label);
      }
    });
  }

  testWidgets('phones keep the bottom navigation bar', (tester) async {
    await pumpFullApp(tester);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
  });

  testWidgets('grid columns follow the available width', (tester) async {
    expect(AdaptiveGrid.columnsFor(350), 1);
    expect(AdaptiveGrid.columnsFor(700), 2);
    expect(AdaptiveGrid.columnsFor(1200), 3);
    expect(AdaptiveGrid.columnsFor(5000), 3);
  });

  testWidgets('detail pages are centred at a reading width', (tester) async {
    const size = Size(1440, 900);
    final screens = <String, Widget>{
      'lesson': const ReadableWidth(child: LessonScreen(lessonId: 'm5-l2')),
      'project': const ReadableWidth(child: ProjectScreen(projectId: 'p3')),
      'design': const ReadableWidth(child: DesignCaseScreen(caseId: 'sd2')),
      'settings': const ReadableWidth(child: SettingsScreen()),
      for (final lab in Lab.values) 'lab ${lab.id}': ReadableWidth(maxWidth: 960, child: labScreen(lab.id)),
      for (final s in ['qa', 'flashcards', 'mock']) 'prep $s': ReadableWidth(child: prepScreen(s)),
    };
    for (final MapEntry(:key, :value) in screens.entries) {
      await pumpScreen(tester, value, size: size);
      final scaffold = tester.getRect(find.byType(Scaffold).first);
      expect(scaffold.width, lessThanOrEqualTo(960), reason: key);
      expect(scaffold.center.dx, closeTo(size.width / 2, 1), reason: key);
      await _scrollToEnd(tester, key);
    }
  });
}
