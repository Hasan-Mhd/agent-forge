// Release check: every main screen in LIGHT mode at 130% text size on a
// 360 dp phone, scrolled to the end, must lay out without overflow.
import 'package:agent_forge/core/router/app_router.dart';
import 'package:agent_forge/data/curriculum/curriculum.dart';
import 'package:agent_forge/features/interview/design_screens.dart';
import 'package:agent_forge/features/interview/interview_screen.dart';
import 'package:agent_forge/features/labs/bughunt/bug_hunt_screen.dart';
import 'package:agent_forge/features/labs/bughunt/traces.dart';
import 'package:agent_forge/features/labs/debugger/challenges.dart';
import 'package:agent_forge/features/labs/debugger/debugger_screen.dart';
import 'package:agent_forge/features/labs/lab_catalog.dart';
import 'package:agent_forge/features/labs/labs_screen.dart';
import 'package:agent_forge/features/lesson/lesson_screen.dart';
import 'package:agent_forge/features/onboarding/onboarding_screen.dart';
import 'package:agent_forge/features/projects/project_screen.dart';
import 'package:agent_forge/features/projects/projects_screen.dart';
import 'package:agent_forge/features/resources/resources_screen.dart';
import 'package:agent_forge/features/roadmap/module_screen.dart';
import 'package:agent_forge/features/roadmap/roadmap_screen.dart';
import 'package:agent_forge/features/search/search_screen.dart';
import 'package:agent_forge/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

const _size = Size(360, 740);
const _scale = 1.3;

Future<void> _sweep(WidgetTester tester, String name, Widget screen, {bool onboarded = true}) async {
  await pumpScreen(tester, screen, size: _size, dark: false, textScale: _scale, onboarded: onboarded);
  expect(tester.takeException(), isNull, reason: '$name (top)');
  final scrollables = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
  if (scrollables.evaluate().isNotEmpty) {
    for (var i = 0; i < 60; i++) {
      final pos = tester.state<ScrollableState>(scrollables.first).position;
      if (pos.pixels >= pos.maxScrollExtent) break;
      final rect = tester.getRect(scrollables.first);
      await tester.dragFrom(Offset(rect.left + 4, rect.center.dy), const Offset(0, -600));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$name (scroll $i)');
    }
  }
}

void main() {
  testWidgets('roadmap, module, lessons (light, 130% text)', (tester) async {
    await _sweep(tester, 'dashboard', const RoadmapScreen());
    await _sweep(tester, 'module 6', const ModuleScreen(moduleId: 'm6'));
    for (final id in ['m1-l1', 'm5-l2', 'm6-l3', 'm8-l3']) {
      await _sweep(tester, 'lesson $id', LessonScreen(lessonId: id));
    }
    expect(Curriculum.lessonById('m6-l3'), isNotNull);
  });

  testWidgets('labs (light, 130% text)', (tester) async {
    await _sweep(tester, 'labs hub', const LabsScreen());
    for (final lab in Lab.values) {
      await _sweep(tester, 'lab ${lab.id}', labScreen(lab.id));
    }
    await _sweep(tester, 'debugger s3', DebugChallengeScreen(challenge: debugChallenges[6]));
    await _sweep(tester, 'bug b4', BugTraceScreen(trace: bugTraces[3]));
  });

  testWidgets('projects, interview, resources, settings (light, 130% text)', (tester) async {
    await _sweep(tester, 'projects', const ProjectsScreen());
    await _sweep(tester, 'project p4', const ProjectScreen(projectId: 'p4'));
    await _sweep(tester, 'interview', const InterviewScreen());
    for (final s in ['qa', 'design', 'flashcards', 'star', 'mock']) {
      await _sweep(tester, 'prep $s', prepScreen(s));
    }
    await _sweep(tester, 'design sd4', const DesignCaseScreen(caseId: 'sd4'));
    await _sweep(tester, 'resources', const ResourcesScreen());
    await _sweep(tester, 'search', const SearchScreen());
    await _sweep(tester, 'settings', const SettingsScreen());
    await _sweep(tester, 'onboarding', const OnboardingScreen(), onboarded: false);
  });
}
