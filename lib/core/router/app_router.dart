import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/interview/design_screens.dart';
import '../../features/interview/flashcards_screen.dart';
import '../../features/interview/interview_screen.dart';
import '../../features/interview/mock/mock_screen.dart';
import '../../features/interview/qa_bank_screen.dart';
import '../../features/interview/star_screen.dart';
import '../../features/labs/architecture/architecture_screen.dart';
import '../../features/labs/bughunt/bug_hunt_screen.dart';
import '../../features/labs/cost/cost_screen.dart';
import '../../features/labs/debugger/debugger_screen.dart';
import '../../features/labs/lab_catalog.dart';
import '../../features/labs/labs_screen.dart';
import '../../features/labs/mcp/mcp_builder_screen.dart';
import '../../features/labs/rag/rag_screen.dart';
import '../../features/lesson/lesson_screen.dart';
import '../../features/onboarding/onboarding_screen.dart';
import '../../features/projects/project_screen.dart';
import '../../features/projects/projects_screen.dart';
import '../../features/resources/resources_screen.dart';
import '../../features/roadmap/module_screen.dart';
import '../../features/roadmap/roadmap_screen.dart';
import '../../features/search/search_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/shell/main_shell.dart';
import '../state/providers.dart';
import '../widgets/responsive.dart';

abstract final class Routes {
  static const roadmap = '/roadmap';
  static const labs = '/labs';
  static const projects = '/projects';
  static const interview = '/interview';
  static const resources = '/resources';
  static const onboarding = '/onboarding';
  static const settings = '/settings';
  static const search = '/search';

  /// Module detail lives inside the Roadmap tab (bottom nav stays visible).
  static String module(String moduleId) => '/roadmap/module/$moduleId';

  /// The lesson reader is full-screen, above the shell.
  static String lesson(String lessonId) => '/lesson/$lessonId';

  /// Labs are full-screen too (keyboard-heavy).
  static String lab(String labId) => '/lab/$labId';

  /// Project detail stays inside the Projects tab.
  static String project(String id) => '/projects/$id';

  /// Interview prep sections are full-screen: qa, design, flashcards, star, mock.
  static String prep(String section) => '/prep/$section';
  static String designCase(String id) => '/prep/design/$id';
}

final _rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');

final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    navigatorKey: _rootKey,
    initialLocation: Routes.roadmap,
    // First launch goes through onboarding; afterwards it is skipped.
    redirect: (context, state) {
      final onboarded = ref.read(settingsProvider).onboarded;
      final atOnboarding = state.matchedLocation == Routes.onboarding;
      if (!onboarded && !atOnboarding) return Routes.onboarding;
      if (onboarded && atOnboarding) return Routes.roadmap;
      return null;
    },
    routes: [
      GoRoute(path: Routes.onboarding, builder: (_, _) => const ReadableWidth(maxWidth: 680, child: OnboardingScreen())),
      GoRoute(
        path: Routes.settings,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const ReadableWidth(child: SettingsScreen()),
      ),
      GoRoute(
        path: Routes.search,
        parentNavigatorKey: _rootKey,
        builder: (_, _) => const ReadableWidth(child: SearchScreen()),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => MainShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.roadmap,
              builder: (_, _) => const RoadmapScreen(),
              routes: [
                GoRoute(
                  path: 'module/:id',
                  builder: (_, s) => ReadableWidth(child: ModuleScreen(moduleId: s.pathParameters['id']!)),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.labs, builder: (_, _) => const LabsScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(
              path: Routes.projects,
              builder: (_, _) => const ProjectsScreen(),
              routes: [
                GoRoute(
                  path: ':id',
                  builder: (_, s) => ReadableWidth(child: ProjectScreen(projectId: s.pathParameters['id']!)),
                ),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.interview, builder: (_, _) => const InterviewScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.resources, builder: (_, _) => const ResourcesScreen()),
          ]),
        ],
      ),
      GoRoute(
        path: '/lesson/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, s) => ReadableWidth(child: LessonScreen(lessonId: s.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/lab/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, s) => ReadableWidth(maxWidth: 960, child: labScreen(s.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/prep/design/:id',
        parentNavigatorKey: _rootKey,
        builder: (_, s) => ReadableWidth(child: DesignCaseScreen(caseId: s.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/prep/:section',
        parentNavigatorKey: _rootKey,
        builder: (_, s) => ReadableWidth(child: prepScreen(s.pathParameters['section']!)),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Screen for a lab id; unknown ids show a not-found page.
Widget labScreen(String id) => switch (Lab.byId(id)) {
      Lab.debugger => const DebuggerScreen(),
      Lab.architecture => const ArchitectureScreen(),
      Lab.cost => const CostScreen(),
      Lab.rag => const RagScreen(),
      Lab.mcp => const McpBuilderScreen(),
      Lab.bugHunt => const BugHuntScreen(),
      null => const NotFoundScreen(what: 'lab'),
    };

/// Screen for an interview-prep section.
Widget prepScreen(String section) => switch (section) {
      'qa' => const QaBankScreen(),
      'design' => const DesignListScreen(),
      'flashcards' => const FlashcardsScreen(),
      'star' => const StarListScreen(),
      'mock' => const MockScreen(),
      _ => const NotFoundScreen(what: 'section'),
    };
