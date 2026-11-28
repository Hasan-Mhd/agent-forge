import 'dart:math' as math;

import 'package:agent_forge/core/router/app_router.dart';
import 'package:agent_forge/core/state/providers.dart';
import 'package:agent_forge/data/persistence/key_value_store.dart';
import 'package:agent_forge/data/persistence/progress_repository.dart';
import 'package:agent_forge/features/interview/data/behavioral.dart';
import 'package:agent_forge/features/interview/data/qa_bank.dart';
import 'package:agent_forge/features/interview/data/system_design.dart';
import 'package:agent_forge/features/interview/design_screens.dart';
import 'package:agent_forge/features/interview/flashcards_screen.dart';
import 'package:agent_forge/features/interview/interview_screen.dart';
import 'package:agent_forge/features/interview/mock/mock_interview.dart';
import 'package:agent_forge/features/interview/mock/mock_screen.dart';
import 'package:agent_forge/features/interview/star_screen.dart';
import 'package:agent_forge/features/projects/data/projects.dart';
import 'package:agent_forge/features/projects/project_screen.dart';
import 'package:agent_forge/features/projects/projects_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

final fixedSession = buildSession(math.Random(1));
final mockOverride = mockSessionBuilderProvider.overrideWithValue(() => fixedSession);

Future<void> scrollToEnd(WidgetTester tester) async {
  await tester.drag(mainScrollable, const Offset(0, -30000));
  await tester.pumpAndSettle();
}

/// Taps every ExpansionTile once (they all start collapsed), scrolling down
/// through the lazily built list until the end.
Future<void> expandAll(WidgetTester tester) async {
  String titleOf(ExpansionTile w) => (w.title as Text).data!;
  final opened = <String>{};
  for (var guard = 0; guard < 80; guard++) {
    final pending = tester
        .widgetList<ExpansionTile>(find.byType(ExpansionTile))
        .where((w) => !opened.contains(titleOf(w)))
        .toList();
    if (pending.isNotEmpty) {
      final widget = pending.first;
      opened.add(titleOf(widget));
      final tile = find.byWidget(widget);
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: tile, matching: find.text(titleOf(widget))).first);
      await tester.pumpAndSettle();
      continue;
    }
    final position = tester.state<ScrollableState>(mainScrollable).position;
    if (position.pixels >= position.maxScrollExtent) return;
    await tester.drag(mainScrollable, const Offset(0, -400));
    await tester.pumpAndSettle();
  }
}
void main() {
  group('layout sweep', () {
    for (final width in [320.0, 390.0]) {
      final size = Size(width, 720);
      final w = width.toInt();

      testWidgets('projects tab + 6 projects @${w}dp', (tester) async {
        await pumpScreen(tester, const ProjectsScreen(), size: size);
        await scrollToEnd(tester);
        expect(tester.takeException(), isNull);
        for (final p in portfolioProjects) {
          await pumpScreen(tester, ProjectScreen(projectId: p.id), size: size);
          await reveal(tester, find.text('Preview README'), step: 300);
          await tester.tap(find.text('Preview README'));
          await tester.pumpAndSettle();
          await scrollToEnd(tester);
          expect(tester.takeException(), isNull, reason: p.id);
        }
      });

      testWidgets('interview hub, Q&A bank, design cases @${w}dp', (tester) async {
        await pumpScreen(tester, const InterviewScreen(), size: size);
        await scrollToEnd(tester);
        expect(tester.takeException(), isNull);

        await pumpScreen(tester, prepScreen('qa'), size: size);
        await tester.tap(find.text(qaBank.first.question));
        await tester.pumpAndSettle();
        await scrollToEnd(tester);
        expect(tester.takeException(), isNull);

        await pumpScreen(tester, const DesignListScreen(), size: size);
        await scrollToEnd(tester);
        for (final c in designCases) {
          await pumpScreen(tester, DesignCaseScreen(caseId: c.id), size: size);
          await expandAll(tester);
          await scrollToEnd(tester);
          expect(tester.takeException(), isNull, reason: c.id);
        }
      });

      testWidgets('flashcards, STAR and mock interview @${w}dp', (tester) async {
        await pumpScreen(tester, const FlashcardsScreen(), size: size);
        await tester.tap(find.text('Show answer'));
        await tester.pumpAndSettle();
        await scrollToEnd(tester);
        expect(tester.takeException(), isNull);

        await pumpScreen(tester, const StarListScreen(), size: size);
        await scrollToEnd(tester);
        await pumpScreen(tester, StarEditorScreen(question: behavioralQuestions.first), size: size);
        await scrollToEnd(tester);
        expect(tester.takeException(), isNull);

        await pumpScreen(tester, const MockScreen(), size: size, extra: [mockOverride]);
        await tester.tap(find.text('Start mock interview'));
        await tester.pump();
        for (var i = 0; i < fixedSession.length; i++) {
          await tester.drag(mainScrollable, const Offset(0, -30000));
          await tester.pump();
          expect(tester.takeException(), isNull, reason: 'mock q$i');
          await tester.tap(find.text(i == fixedSession.length - 1 ? 'Finish' : 'Skip'));
          await tester.pump();
        }
        await tester.pumpAndSettle();
        await expandAll(tester);
        await scrollToEnd(tester);
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('project: checking every milestone pays XP once; README reflects progress', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    final p = portfolioProjects.first;
    await pumpScreen(tester, ProjectScreen(projectId: p.id));
    for (final (i, m) in p.milestones.indexed) {
      final box = find.text('${i + 1}. ${m.title}');
      await reveal(tester, box);
      await tester.tap(box);
      await tester.pumpAndSettle();
    }
    final c = containerOf(tester);
    expect(c.read(progressProvider).xp, projectCompletionXp);
    expect(find.text('Project shipped · +$projectCompletionXp XP'), findsOneWidget);

    await reveal(tester, find.text('Copy README.md'));
    await tester.tap(find.text('Copy README.md'));
    await tester.pump();
    expect(copied, contains('# ${p.title}'));
    expect(copied, contains('- [x] ${p.milestones.last.title}'));
  });

  testWidgets('project: repo URL validates and persists', (tester) async {
    final store = MemoryKeyValueStore();
    final p = portfolioProjects[2];
    await pumpScreen(tester, ProjectScreen(projectId: p.id), store: store);
    final field = find.widgetWithText(TextField, 'https://github.com/you/project');
    await reveal(tester, field);
    await tester.enterText(field, 'not a url');
    await tester.pump();
    expect(find.text('Use https://github.com/owner/repo'), findsOneWidget);
    await tester.enterText(field, 'https://github.com/ana/mcp-suite');
    await tester.pump();
    expect(ProgressRepository(store).loadProjects()[p.id]!.repoUrl, 'https://github.com/ana/mcp-suite');
  });

  testWidgets('Q&A bank: search and category filters', (tester) async {
    await pumpScreen(tester, prepScreen('qa'));
    expect(find.text('64 questions'), findsOneWidget);
    await tester.tap(find.text('Frameworks'));
    await tester.pumpAndSettle();
    expect(find.text('16 questions'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Reciprocal Rank Fusion');
    await tester.pumpAndSettle();
    expect(find.text('0 questions'), findsOneWidget);
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(find.text('1 questions'), findsOneWidget);
    expect(find.textContaining('hybrid search'), findsWidgets);
  });

  testWidgets('flashcards: grading schedules cards and respects 10 new per day', (tester) async {
    final store = MemoryKeyValueStore();
    await pumpScreen(tester, const FlashcardsScreen(), store: store);
    expect(find.textContaining('10 in today'), findsOneWidget);
    for (var i = 0; i < newCardsPerDay; i++) {
      await tester.tap(find.text('Show answer'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(OutlinedButton, 'Easy'));
      await tester.pumpAndSettle();
    }
    expect(find.text('All caught up'), findsOneWidget);
    final srs = ProgressRepository(store).loadSrs();
    expect(srs.length, newCardsPerDay);
    expect(srs.values.every((c) => c.intervalDays == 3), isTrue, reason: 'Easy on a new card = 3 days');
  });

  testWidgets('flashcards: Again keeps the card in today\'s queue', (tester) async {
    await pumpScreen(tester, const FlashcardsScreen());
    final first = qaBank.first.question;
    expect(find.text(first), findsOneWidget);
    await tester.tap(find.text('Show answer'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Again'));
    await tester.pumpAndSettle();
    expect(find.textContaining('10 in today'), findsOneWidget, reason: '1 relearn + 9 new');
  });

  testWidgets('STAR: a saved story persists and shows as drafted', (tester) async {
    final store = MemoryKeyValueStore();
    final q = behavioralQuestions.first;
    await pumpScreen(tester, StarEditorScreen(question: q), store: store);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Our RAG bot started inventing refund amounts after a policy update.');
    await tester.enterText(fields.at(1), 'I owned answer quality for the support copilot.');
    await reveal(tester, find.byType(TextField).at(3));
    await tester.enterText(find.byType(TextField).at(2), 'I traced failures, found stale chunks, added citation checks.');
    await tester.enterText(find.byType(TextField).at(3), 'Faithfulness rose from 0.71 to 0.93 in two weeks.');
    await tester.pump();
    await reveal(tester, find.text('Save story'));
    await tester.tap(find.text('Save story'));
    await tester.pumpAndSettle();
    final stories = ProgressRepository(store).loadStories();
    expect(stories.single.questionId, q.id);
    expect(stories.single.result, contains('0.93'));
    expect(find.text('Result is quantified'), findsOneWidget);
  });

  testWidgets('mock: perfect run scores ≥ 95 and is saved to history', (tester) async {
    final store = MemoryKeyValueStore();
    await pumpScreen(tester, const MockScreen(), store: store, extra: [mockOverride]);
    await tester.tap(find.text('Start mock interview'));
    await tester.pump();
    for (final (i, q) in fixedSession.indexed) {
      final option = find.text(q.options[q.answer]);
      await tester.scrollUntilVisible(option, 300, scrollable: mainScrollable);
      await tester.tap(option);
      await tester.pump();
      final next = find.text(i == fixedSession.length - 1 ? 'Finish' : 'Next');
      await tester.scrollUntilVisible(next, 300, scrollable: mainScrollable);
      await tester.tap(next);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.text('Interview-ready'), findsOneWidget);
    final history = ProgressRepository(store).loadLabs()['mock.history'] as List;
    expect(((history.first as Map)['score'] as num).toInt(), greaterThanOrEqualTo(95));
  });

  testWidgets('mock: the clock advances to the next question on timeout', (tester) async {
    await pumpScreen(tester, const MockScreen(), extra: [mockOverride]);
    await tester.tap(find.text('Start mock interview'));
    await tester.pump();
    expect(find.text('Question 1 of 10'), findsOneWidget);
    await tester.pump(const Duration(seconds: MockConfig.secondsPerQuestion));
    await tester.pump();
    expect(find.text('Question 2 of 10'), findsOneWidget);
    // Leave the screen so the periodic timer is cancelled.
    await tester.pumpWidget(const SizedBox());
  });
}
