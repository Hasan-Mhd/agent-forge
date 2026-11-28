// Writes PNG renders of key screens when RENDER_OUT=<dir> is set:
//   $env:RENDER_OUT="build/renders"; flutter test test/render_screens_test.dart
// Skipped otherwise, so the normal suite stays fast.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:agent_forge/app.dart';
import 'package:agent_forge/core/ai/byok.dart';
import 'package:agent_forge/core/state/providers.dart';
import 'package:agent_forge/features/onboarding/onboarding_screen.dart';
import 'package:agent_forge/features/resources/resources_screen.dart';
import 'package:agent_forge/features/search/search_screen.dart';
import 'package:agent_forge/features/settings/settings_screen.dart';
import 'package:agent_forge/core/theme/app_theme.dart';
import 'package:agent_forge/features/interview/data/behavioral.dart';
import 'package:agent_forge/features/interview/data/qa_bank.dart';
import 'package:agent_forge/features/interview/design_screens.dart';
import 'package:agent_forge/features/interview/flashcards_screen.dart';
import 'package:agent_forge/features/interview/interview_screen.dart';
import 'package:agent_forge/features/interview/mock/mock_interview.dart';
import 'package:agent_forge/features/interview/mock/mock_screen.dart';
import 'package:agent_forge/features/interview/qa_bank_screen.dart';
import 'package:agent_forge/features/interview/star_screen.dart';
import 'package:agent_forge/features/labs/architecture/architecture_screen.dart';
import 'package:agent_forge/features/projects/project_screen.dart';
import 'package:agent_forge/features/projects/projects_screen.dart';
import 'package:agent_forge/features/labs/bughunt/bug_hunt_screen.dart';
import 'package:agent_forge/features/labs/bughunt/traces.dart';
import 'package:agent_forge/features/labs/cost/cost_screen.dart';
import 'package:agent_forge/features/labs/debugger/challenges.dart';
import 'package:agent_forge/features/labs/debugger/debugger_screen.dart';
import 'package:agent_forge/features/labs/labs_screen.dart';
import 'package:agent_forge/features/labs/mcp/mcp_builder_screen.dart';
import 'package:agent_forge/features/labs/rag/rag_screen.dart';
import 'package:agent_forge/data/curriculum/curriculum.dart';
import 'package:agent_forge/data/models/day.dart';
import 'package:agent_forge/data/models/user_progress.dart';
import 'package:agent_forge/data/persistence/key_value_store.dart';
import 'package:agent_forge/data/persistence/progress_repository.dart';
import 'package:agent_forge/data/persistence/settings_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

final _out = Platform.environment['RENDER_OUT'];

Future<void> _loadIconFont() async {
  final l = FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await l.load();
}

/// A learner a few days in: modules 1–2 partly done, a streak going.
MemoryKeyValueStore _seeded() {
  final today = Day.today();
  var p = const UserProgress();
  final lessons = [...Curriculum.modules[0].lessons, ...Curriculum.modules[1].lessons.take(2),
    Curriculum.modules[3].lessons.first, Curriculum.modules[4].lessons.first];
  for (final (i, l) in lessons.indexed) {
    final day = today - (lessons.length - 1 - i) ~/ 2;
    p = p.completeLesson(l, day).recordQuiz(l.id, i.isEven ? 3 : 2, day);
  }
  final store = MemoryKeyValueStore();
  ProgressRepository(store).saveProgress(p.openLesson(Curriculum.modules[1].lessons[2].id));
  return store;
}

/// Scrolls so the text [label] sits near the top of the viewport.
Future<void> _align(WidgetTester tester, String label) async {
  final f = find.text(label);
  await reveal(tester, f);
  Scrollable.ensureVisible(tester.element(f.first), alignment: 0.03);
  await tester.pumpAndSettle();
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name) async {
  await tester.pumpAndSettle();
  await tester.runAsync(GoogleFonts.pendingFonts);
  await tester.pump();
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_out/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('render phase 6', skip: _out == null, (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await tester.runAsync(_loadIconFont);
    final store = _seeded();
    store.write(StoreBox.bookmarks, 'res:dlai-langgraph', true);
    tester.view
      ..physicalSize = const Size(390, 844) * 2
      ..devicePixelRatio = 2;
    final shots = <(String, Widget, bool, Future<void> Function())>[
      ('p6_onboard_1', const OnboardingScreen(), false, () async {}),
      ('p6_onboard_3', const OnboardingScreen(), false, () async {
        await tester.tap(find.text('Get started'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Developer'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('AI Agents Engineer'));
        await tester.pumpAndSettle();
      }),
      ('p6_resources', const ResourcesScreen(), true, () async {
        await tester.drag(mainScrollable, const Offset(0, -380));
      }),
      ('p6_search', const SearchScreen(), true, () async {
        await tester.enterText(find.byType(TextField), 'prompt injection');
        await tester.pumpAndSettle();
      }),
      ('p6_settings', const SettingsScreen(), true, () async {
        await tester.drag(mainScrollable, const Offset(0, -260));
      }),
    ];
    for (final (name, screen, onboarded, action) in shots) {
      SharedPreferences.setMockInitialValues({'theme_mode': 'dark', 'onboarded': onboarded});
      final prefs = await SharedPreferences.getInstance();
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(
          key: UniqueKey(),
          overrides: [
            progressRepositoryProvider.overrideWithValue(ProgressRepository(store)),
            settingsRepositoryProvider.overrideWithValue(SettingsRepository(prefs)),
            secretStoreProvider.overrideWithValue(MemorySecretStore()),
          ],
          child: MaterialApp(theme: AppTheme.dark(), debugShowCheckedModeBanner: false, home: screen),
        ),
      ));
      await tester.pumpAndSettle();
      await action();
      await _shot(tester, key, name);
    }
    tester.view.reset();
  });

  testWidgets('render phase 5', skip: _out == null, (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await tester.runAsync(_loadIconFont);
    final store = _seeded();
    store.write(StoreBox.projects, 'p2', {
      'milestones': ['corpus', 'ingest', 'index', 'retrieve'],
      'repo': 'https://github.com/ana/policy-copilot',
    });
    SharedPreferences.setMockInitialValues({'theme_mode': 'dark', 'onboarded': true});
    final prefs = await SharedPreferences.getInstance();
    tester.view
      ..physicalSize = const Size(390, 844) * 2
      ..devicePixelRatio = 2;
    final session = buildSession(math.Random(3));
    final shots = <(String, Widget, Future<void> Function())>[
      ('p5_projects', const ProjectsScreen(), () async {}),
      ('p5_project_top', const ProjectScreen(projectId: 'p2'), () async {}),
      ('p5_project_arch', const ProjectScreen(projectId: 'p2'), () => _align(tester, 'SYSTEM ARCHITECTURE')),
      ('p5_project_check', const ProjectScreen(projectId: 'p2'), () => _align(tester, 'IMPLEMENTATION CHECKLIST')),
      ('p5_project_resume', const ProjectScreen(projectId: 'p2'), () => _align(tester, 'RESUME BULLETS (ATS-FRIENDLY)')),
      ('p5_interview', const InterviewScreen(), () async {}),
      ('p5_qa', const QaBankScreen(), () async {
        await _align(tester, qaBank[6].question);
        await tester.tap(find.text(qaBank[6].question));
        await tester.pumpAndSettle();
      }),
      ('p5_design', const DesignCaseScreen(caseId: 'sd1'), () async {
        await _align(tester, 'Architecture');
        await tester.tap(find.text('Architecture'));
        await tester.pumpAndSettle();
      }),
      ('p5_flash', const FlashcardsScreen(), () async {
        await tester.tap(find.text('Show answer'));
        await tester.pumpAndSettle();
      }),
      ('p5_star', StarEditorScreen(question: behavioralQuestions[5]), () async {}),
      ('p5_mock', const MockScreen(), () async {
        await tester.tap(find.text('Start mock interview'));
        await tester.pump();
        await tester.tap(find.text(session.first.options[1]));
        await tester.pump(const Duration(seconds: 23));
      }),
      ('p5_mock_results', const MockScreen(), () async {
        await tester.tap(find.text('Start mock interview'));
        await tester.pump();
        for (final (i, q) in session.indexed) {
          final o = find.text(q.options[i % 3 == 0 ? (q.answer + 1) % q.options.length : q.answer]);
          await tester.scrollUntilVisible(o, 300, scrollable: mainScrollable);
          await tester.tap(o);
          await tester.pump(const Duration(seconds: 20));
          final next = find.text(i == session.length - 1 ? 'Finish' : 'Next');
          await tester.scrollUntilVisible(next, 300, scrollable: mainScrollable);
          await tester.tap(next);
          await tester.pump();
        }
        await tester.pumpAndSettle();
        await _align(tester, 'BY QUESTION TYPE');
      }),
    ];
    for (final (name, screen, action) in shots) {
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(
          key: UniqueKey(),
          overrides: [
            progressRepositoryProvider.overrideWithValue(ProgressRepository(store)),
            settingsRepositoryProvider.overrideWithValue(SettingsRepository(prefs)),
            mockSessionBuilderProvider.overrideWithValue(() => session),
          ],
          child: MaterialApp(theme: AppTheme.dark(), debugShowCheckedModeBanner: false, home: screen),
        ),
      ));
      await tester.pumpAndSettle();
      await action();
      if (name == 'p5_mock') {
        await tester.runAsync(GoogleFonts.pendingFonts);
        await tester.pump();
        await tester.runAsync(() async {
          final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          File('$_out/$name.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(bytes!.buffer.asUint8List());
        });
        await tester.pumpWidget(const SizedBox());
        continue;
      }
      await _shot(tester, key, name);
    }
    tester.view.reset();
  });

  testWidgets('render labs', skip: _out == null, (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await tester.runAsync(_loadIconFont);
    final store = _seeded();
    final b = bugTraces[3];
    store
      ..write(StoreBox.labs, 'bug.${b.id}', {'r': b.rootCause.answer, 'f': (b.fix.answer + 1) % 4})
      ..write(StoreBox.labs, 'arch.picks', {'a1': 'workflow', 'a2': 'singleAgent', 'a3': 'multiAgent'})
      ..write(StoreBox.labs, 'rag.settings', {'doc': 'policy', 's': 'documentAware', 'size': 90, 'ov': 10});
    final shots = <(String, Widget, double)>[
      ('labs_hub', const LabsScreen(), 0),
      ('lab_debugger', DebugChallengeScreen(challenge: debugChallenges[5]), 330),
      ('lab_arch', const ArchitectureScreen(), 260),
      ('lab_cost', const CostScreen(), 120),
      ('lab_rag', const RagScreen(), 420),
      ('lab_mcp', const McpBuilderScreen(), 1250),
      ('lab_bug', BugTraceScreen(trace: b), 0),
      ('lab_bug_answers', BugTraceScreen(trace: b), 900),
    ];
    SharedPreferences.setMockInitialValues({'theme_mode': 'dark', 'onboarded': true});
    final prefs = await SharedPreferences.getInstance();
    tester.view
      ..physicalSize = const Size(390, 844) * 2
      ..devicePixelRatio = 2;
    for (final (name, screen, scroll) in shots) {
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(
          key: UniqueKey(),
          overrides: [
            progressRepositoryProvider.overrideWithValue(ProgressRepository(store)),
            settingsRepositoryProvider.overrideWithValue(SettingsRepository(prefs)),
          ],
          child: MaterialApp(theme: AppTheme.dark(), debugShowCheckedModeBanner: false, home: screen),
        ),
      ));
      await tester.pumpAndSettle();
      if (name == 'lab_debugger') {
        await tester.tap(find.text('Validate'));
        await tester.pumpAndSettle();
      }
      if (scroll > 0) await tester.drag(mainScrollable, Offset(0, -scroll));
      await _shot(tester, key, name);
    }
    tester.view.reset();
  });

  testWidgets('render screens', skip: _out == null, (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    await tester.runAsync(_loadIconFont);
    for (final theme in ['dark', 'light']) {
      SharedPreferences.setMockInitialValues({'theme_mode': theme, 'onboarded': true});
      final prefs = await SharedPreferences.getInstance();
      tester.view
        ..physicalSize = const Size(390, 844) * 2
        ..devicePixelRatio = 2;
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: ProviderScope(
          key: UniqueKey(),
          overrides: [
            progressRepositoryProvider.overrideWithValue(ProgressRepository(_seeded())),
            settingsRepositoryProvider.overrideWithValue(SettingsRepository(prefs)),
          ],
          child: const AgentForgeApp(),
        ),
      ));
      await _shot(tester, key, '${theme}_dashboard_top');
      await tester.drag(mainScrollable, const Offset(0, -620));
      await _shot(tester, key, '${theme}_dashboard_radar');

      final router = GoRouter.of(tester.element(find.byType(NavigationBar)));
      router.go('/roadmap/module/m4');
      await _shot(tester, key, '${theme}_module');

      router.push('/lesson/m5-l2');
      await _shot(tester, key, '${theme}_lesson_top');
      for (final (name, finder) in [
        ('flow', find.text('Architecture flow')),
        ('code', find.text('Code examples')),
        ('quiz', find.text('Knowledge check')),
      ]) {
        await tester.scrollUntilVisible(finder, 500, scrollable: mainScrollable, maxScrolls: 200);
        // Align the section heading near the top of the viewport.
        Scrollable.ensureVisible(tester.element(finder), alignment: 0.02);
        await _shot(tester, key, '${theme}_lesson_$name');
      }
      router.pop();
      await tester.pumpAndSettle();
    }
    tester.view.reset();
  });
}
