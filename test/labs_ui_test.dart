import 'package:agent_forge/core/state/providers.dart';
import 'package:agent_forge/core/router/app_router.dart';
import 'package:agent_forge/data/persistence/key_value_store.dart';
import 'package:agent_forge/features/labs/architecture/architecture_screen.dart';
import 'package:agent_forge/features/labs/architecture/scenarios.dart';
import 'package:agent_forge/features/labs/bughunt/bug_hunt_screen.dart';
import 'package:agent_forge/features/labs/bughunt/traces.dart';
import 'package:agent_forge/features/labs/cost/cost_screen.dart';
import 'package:agent_forge/features/labs/debugger/challenges.dart';
import 'package:agent_forge/features/labs/debugger/debugger_screen.dart';
import 'package:agent_forge/features/labs/lab_catalog.dart';
import 'package:agent_forge/features/labs/labs_screen.dart';
import 'package:agent_forge/features/labs/mcp/mcp_builder_screen.dart';
import 'package:agent_forge/features/labs/rag/chunking.dart';
import 'package:agent_forge/features/labs/rag/rag_docs.dart';
import 'package:agent_forge/features/labs/rag/rag_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

int xp(WidgetTester tester) => containerOf(tester).read(progressProvider).xp;

/// Store pre-seeded with answers for every bug trace (half right, half wrong)
/// and every architecture scenario, so revealed states are swept too.
MemoryKeyValueStore answeredStore() {
  final store = MemoryKeyValueStore();
  for (final (i, b) in bugTraces.indexed) {
    store.write(StoreBox.labs, 'bug.${b.id}', {
      'r': b.rootCause.answer,
      'f': i.isEven ? b.fix.answer : (b.fix.answer + 1) % 4,
    });
  }
  store.write(StoreBox.labs, 'arch.picks', {
    for (final (i, s) in archScenarios.indexed) s.id: Architecture.values[i % 4].name,
  });
  return store;
}

void main() {
  group('layout sweep', () {
    for (final width in [320.0, 390.0]) {
      final size = Size(width, 720);
      final w = width.toInt();

      testWidgets('hub + all six labs @${w}dp', (tester) async {
        await pumpScreen(tester, const LabsScreen(), size: size);
        await reveal(tester, find.text(Lab.bugHunt.title));
        expect(tester.takeException(), isNull);
        for (final lab in Lab.values) {
          await pumpScreen(tester, labScreen(lab.id), size: size, store: answeredStore());
          // Scroll to the end of each lab page.
          await tester.drag(mainScrollable, const Offset(0, -20000));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: lab.id);
        }
      });

      testWidgets('every debugger challenge @${w}dp', (tester) async {
        for (final c in debugChallenges) {
          await pumpScreen(tester, DebugChallengeScreen(challenge: c), size: size);
          await tester.tap(find.text('Validate'));
          await tester.pumpAndSettle();
          await reveal(tester, find.text('Show a reference solution'));
          expect(tester.takeException(), isNull, reason: c.id);
        }
      });

      testWidgets('every bug trace (answered) @${w}dp', (tester) async {
        for (final b in bugTraces) {
          await pumpScreen(tester, BugTraceScreen(trace: b), size: size, store: answeredStore());
          await reveal(tester, find.text('Answers are saved on this device.'));
          expect(tester.takeException(), isNull, reason: b.id);
        }
      });

      testWidgets('all architecture scenarios (answered) @${w}dp', (tester) async {
        await pumpScreen(tester, const ArchitectureScreen(), size: size, store: answeredStore());
        for (var i = 0; i < archScenarios.length; i++) {
          await reveal(tester, find.text('Next'));
          expect(tester.takeException(), isNull, reason: archScenarios[i].id);
          if (i < archScenarios.length - 1) {
            await tester.tap(find.text('Next'));
            await tester.pumpAndSettle();
            await tester.drag(mainScrollable, const Offset(0, 20000));
            await tester.pumpAndSettle();
          }
        }
      });
    }
  });

  testWidgets('hub opens a lab full-screen', (tester) async {
    await pumpFullApp(tester);
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Labs')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(Lab.cost.title));
    await tester.pumpAndSettle();
    expect(find.byType(CostScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('debugger: broken fails, reference passes and pays XP once', (tester) async {
    final c = debugChallenges.firstWhere((c) => c.id == 's1');
    await pumpScreen(tester, DebugChallengeScreen(challenge: c));
    await tester.tap(find.text('Validate'));
    await tester.pumpAndSettle();
    expect(find.textContaining('json.syntax'), findsOneWidget);
    expect(xp(tester), 0);

    await tester.enterText(find.byType(TextField), c.reference);
    await tester.tap(find.text('Validate'));
    await tester.pumpAndSettle();
    expect(find.text('Challenge solved · +${LabXp.debugger} XP'), findsOneWidget);
    expect(xp(tester), LabXp.debugger);

    await tester.tap(find.text('Validate'));
    await tester.pumpAndSettle();
    expect(xp(tester), LabXp.debugger, reason: 'no double award');
    expect(find.text('Solved'), findsOneWidget);
  });

  testWidgets('architecture: best pick pays XP and reveals reasoning', (tester) async {
    await pumpScreen(tester, const ArchitectureScreen());
    final s = archScenarios.first;
    await reveal(tester, find.text(s.best.label));
    await tester.tap(find.text(s.best.label));
    await tester.pumpAndSettle();
    expect(find.text('Best · 2 pts'), findsOneWidget);
    await reveal(tester, find.text(s.why[Architecture.multiAgent]!));
    expect(xp(tester), LabXp.architecture);
    await reveal(tester, find.text('Score 2/24'), step: -400);
  });

  testWidgets('cost: switching tier and disabling caching update results', (tester) async {
    await pumpScreen(tester, const CostScreen());
    expect(find.textContaining('Caching saves'), findsOneWidget);
    await tester.tap(find.textContaining('Fast · '));
    await tester.pumpAndSettle();
    expect(find.textContaining('Input \$0.10'), findsOneWidget);
    await reveal(tester, find.text('Prompt caching'));
    await tester.tap(find.text('Prompt caching'));
    await tester.pumpAndSettle();
    await tester.drag(mainScrollable, const Offset(0, 20000));
    await tester.pumpAndSettle();
    expect(find.textContaining('Caching saves'), findsNothing);
  });

  testWidgets('rag: meeting the challenge pays XP', (tester) async {
    final doc = ragDocs.first;
    // Find a configuration that meets the challenge for this document.
    late RagSettings win;
    outer:
    for (final st in ChunkStrategy.values) {
      for (var size = 20; size <= 200; size += 10) {
        for (final ov in [0, 10, 20]) {
          final s = RagSettings(docId: doc.id, strategy: st, size: size, overlapPct: ov);
          final r = evaluate(chunkDocument(doc.text, st, size: size, overlap: s.overlapWords), doc.queries);
          if (r.complete == r.queries && r.avgContextTokens <= ragTokenBudget) {
            win = s;
            break outer;
          }
        }
      }
    }
    final store = MemoryKeyValueStore();
    store.write(StoreBox.labs, 'rag.settings', win.toJson());
    await pumpScreen(tester, const RagScreen(), store: store);
    expect(find.text('Challenge met'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, win.strategy.label));
    await tester.pumpAndSettle();
    expect(xp(tester), LabXp.rag);
  });

  testWidgets('rag: default settings fail and query tiles expand', (tester) async {
    await pumpScreen(tester, const RagScreen());
    expect(find.text('Challenge met'), findsNothing);
    final q = ragDocs.first.queries.first.q;
    await reveal(tester, find.text(q));
    await tester.tap(find.text(q));
    await tester.pumpAndSettle();
    expect(find.textContaining('Evidence needed:'), findsOneWidget);
  });

  testWidgets('mcp builder: a custom valid tool pays XP; Python tab renders', (tester) async {
    await pumpScreen(tester, const McpBuilderScreen());
    final nameField = find.widgetWithText(TextField, 'Tool name (snake_case)');
    await tester.enterText(nameField, 'lookup_order');
    await tester.pumpAndSettle();
    expect(xp(tester), LabXp.mcp);
    await reveal(tester, find.text('FastMCP'));
    await tester.tap(find.text('FastMCP'));
    await tester.pumpAndSettle();
    expect(find.text('FastMCP server (official Python SDK)'), findsOneWidget);

    await reveal(tester, nameField, step: -400);
    await tester.enterText(nameField, 'Lookup Order');
    await tester.pumpAndSettle();
    await reveal(tester, find.textContaining('builder.tool-identifier'));
  });

  testWidgets('bug hunt: correct root cause and fix clear the case', (tester) async {
    final b = bugTraces.first;
    await pumpScreen(tester, BugTraceScreen(trace: b));
    final root = find.text(b.rootCause.options[b.rootCause.answer]);
    await reveal(tester, root);
    await tester.tap(root);
    await tester.pumpAndSettle();
    final fix = find.text(b.fix.options[b.fix.answer]);
    await reveal(tester, fix);
    await tester.tap(fix);
    await tester.pumpAndSettle();
    expect(xp(tester), LabXp.bugHunt);
    await reveal(tester, find.text('Case cleared: ${b.failureMode}'));
  });
}
