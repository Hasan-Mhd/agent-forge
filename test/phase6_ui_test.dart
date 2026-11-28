import 'dart:convert';

import 'package:agent_forge/app.dart';
import 'package:agent_forge/core/ai/byok.dart';
import 'package:agent_forge/core/state/providers.dart';
import 'package:agent_forge/data/curriculum/curriculum.dart';
import 'package:agent_forge/data/persistence/key_value_store.dart';
import 'package:agent_forge/data/persistence/progress_repository.dart';
import 'package:agent_forge/features/labs/debugger/challenges.dart';
import 'package:agent_forge/features/labs/debugger/debugger_screen.dart';
import 'package:agent_forge/features/lesson/lesson_screen.dart';
import 'package:agent_forge/features/onboarding/onboarding_screen.dart';
import 'package:agent_forge/features/resources/resources_data.dart';
import 'package:agent_forge/features/resources/resources_screen.dart';
import 'package:agent_forge/features/search/search_screen.dart';
import 'package:agent_forge/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers.dart';

ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

/// Fake provider that echoes what it received.
MockClient fakeAnthropic({List<Map<String, Object?>>? log}) => MockClient((req) async {
      final body = jsonDecode(req.body) as Map<String, Object?>;
      log?.add(body);
      return http.Response(
        jsonEncode({
          'content': [
            {'type': 'text', 'text': 'OK from fake model'},
          ],
        }),
        200,
      );
    });

Future<void> saveKey(WidgetTester tester, String key) async {
  final field = find.widgetWithText(TextField, 'API key');
  await reveal(tester, field);
  await tester.enterText(field, key);
  await tester.pump();
  await tester.tap(find.widgetWithText(FilledButton, 'Save'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('first launch: onboarding → personalised roadmap', (tester) async {
    setViewSize(tester, const Size(390, 844));
    final store = MemoryKeyValueStore();
    await tester.pumpWidget(ProviderScope(
      overrides: await testOverrides(store: store, onboarded: false),
      child: const AgentForgeApp(),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);

    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Continue'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue')).onPressed, isNull,
        reason: 'must pick a level first');
    await tester.tap(find.text('Developer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('AI Agents Engineer'));
    await tester.pumpAndSettle();
    expect(find.text('YOUR PLAN'), findsOneWidget);
    await tester.tap(find.text('Start learning'));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.text('Track: AI Agents Engineer'), findsOneWidget);
    expect(find.text(Curriculum.lessonById('m1-l3')!.title), findsOneWidget, reason: 'developer starts at m1-l3');
    final settings = containerOf(tester).read(settingsProvider);
    expect(settings.onboarded, isTrue);
  });

  testWidgets('resources: filters, study queue and persistence', (tester) async {
    final store = MemoryKeyValueStore();
    await pumpScreen(tester, const ResourcesScreen(), store: store);
    expect(find.text('${learningResources.length} resources'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'YouTube'));
    await tester.pumpAndSettle();
    final yt = learningResources.where((r) => r.platform == ResourcePlatform.youtube).length;
    expect(find.text('$yt resources'), findsOneWidget);

    final first = learningResources.firstWhere((r) => r.platform == ResourcePlatform.youtube);
    await reveal(tester, find.text(first.title));
    final card = find.ancestor(of: find.text(first.title), matching: find.byType(ResourceCard));
    await tester.tap(find.descendant(of: card, matching: find.byTooltip('Save to my study queue')));
    await tester.pumpAndSettle();
    expect(ProgressRepository(store).loadBookmarks(), contains(first.bookmarkId));

    await reveal(tester, find.textContaining('My study queue'), step: -400);
    await tester.tap(find.textContaining('My study queue'));
    await tester.pumpAndSettle();
    expect(find.text('1 resources'), findsOneWidget);
  });

  testWidgets('search: query, filter by kind, open a lesson', (tester) async {
    await pumpFullApp(tester);
    await tester.tap(find.byTooltip('Search').first);
    await tester.pumpAndSettle();
    expect(find.byType(SearchScreen), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'chunking reranking');
    await tester.pumpAndSettle();
    final lesson = Curriculum.lessonById('m4-l2')!;
    expect(find.text(lesson.title), findsOneWidget);
    await tester.tap(find.textContaining('Lesson ('));
    await tester.pumpAndSettle();
    await tester.tap(find.text(lesson.title));
    await tester.pumpAndSettle();
    expect(find.byType(LessonScreen), findsOneWidget);
  });

  testWidgets('search: Q&A results open in a sheet', (tester) async {
    await pumpScreen(tester, const SearchScreen());
    await tester.enterText(find.byType(TextField), 'reciprocal rank fusion');
    await tester.pumpAndSettle();
    await tester.tap(find.text('What is hybrid search, and how does Reciprocal Rank Fusion work?'));
    await tester.pumpAndSettle();
    expect(find.text('CONCISE ANSWER'), findsNothing, reason: 'card starts collapsed');
    expect(find.byType(BottomSheet), findsOneWidget);
  });

  testWidgets('settings: BYOK save → test connection → remove', (tester) async {
    final log = <Map<String, Object?>>[];
    await pumpScreen(tester, const SettingsScreen(),
        extra: [httpClientProvider.overrideWithValue(fakeAnthropic(log: log))]);
    final test = find.widgetWithText(OutlinedButton, 'Test connection');
    await reveal(tester, test);
    expect(tester.widget<OutlinedButton>(test).onPressed, isNull, reason: 'disabled without a key');

    await saveKey(tester, 'sk-ant-test-key-123');
    expect(find.text('Anthropic key saved securely'), findsOneWidget);
    expect(find.text('sk-ant-test-key-123'), findsNothing, reason: 'key never displayed after saving');

    await reveal(tester, test);
    await tester.tap(test);
    await tester.pumpAndSettle();
    expect(find.textContaining('Connected. The model replied'), findsOneWidget);
    expect(log.single['model'], 'claude-opus-5-5');

    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'API key'), findsOneWidget);
  });

  testWidgets('settings: reset progress asks first, then wipes data', (tester) async {
    final store = MemoryKeyValueStore();
    await pumpScreen(tester, const SettingsScreen(), store: store);
    final c = containerOf(tester);
    c.read(progressProvider.notifier).completeLesson(Curriculum.allLessons.first);
    expect(c.read(progressProvider).xp, greaterThan(0));

    await reveal(tester, find.text('Reset all progress'));
    await tester.tap(find.text('Reset all progress'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(c.read(progressProvider).xp, greaterThan(0));

    await tester.tap(find.text('Reset all progress'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete everything'));
    await tester.pumpAndSettle();
    expect(c.read(progressProvider).xp, 0);
    expect(store.readAll(StoreBox.progress), isEmpty);
  });

  testWidgets('debugger: live run uses the saved key and fills the ticket slot', (tester) async {
    final log = <Map<String, Object?>>[];
    final c = debugChallenges.firstWhere((c) => c.id == 'p4');
    await pumpScreen(tester, DebugChallengeScreen(challenge: c),
        extra: [httpClientProvider.overrideWithValue(fakeAnthropic(log: log))]);
    await reveal(tester, find.text('Add an API key in Settings'));

    // Save a key via the provider (Settings flow is covered above).
    await containerOf(tester).read(byokProvider.notifier).saveKey('sk-ant-test-key-123');
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Run with my model'));
    await tester.tap(find.text('Run with my model'));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('OK from fake model'));
    final system = log.single['system'] as String;
    expect(system, contains('SYSTEM OVERRIDE'), reason: 'sample injected into {ticket_text}');
    expect(system, isNot(contains('{ticket_text}')));
  });

  group('layout sweep', () {
    for (final width in [320.0, 390.0]) {
      final size = Size(width, 720);
      final w = width.toInt();

      testWidgets('onboarding pages @${w}dp', (tester) async {
        await pumpScreen(tester, const OnboardingScreen(), size: size, onboarded: false);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Get started'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('AI Practitioner'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Automation Freelancer / Agency'));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(Scrollable).last, const Offset(0, -2000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });

      testWidgets('resources, search, settings @${w}dp', (tester) async {
        await pumpScreen(tester, const ResourcesScreen(), size: size);
        await tester.drag(mainScrollable, const Offset(0, -60000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await pumpScreen(tester, const SearchScreen(), size: size);
        await tester.enterText(find.byType(TextField), 'agent');
        await tester.pumpAndSettle();
        await tester.drag(mainScrollable, const Offset(0, -30000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        await pumpScreen(tester, const SettingsScreen(), size: size,
            extra: [httpClientProvider.overrideWithValue(fakeAnthropic())]);
        await tester.drag(mainScrollable, const Offset(0, -5000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await saveKey(tester, 'sk-ant-test-key-123');
        await tester.drag(mainScrollable, const Offset(0, -5000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  });
}
