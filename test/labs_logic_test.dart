import 'dart:convert';

import 'package:agent_forge/data/models/user_progress.dart';
import 'package:agent_forge/features/labs/architecture/scenarios.dart';
import 'package:agent_forge/features/labs/bughunt/traces.dart';
import 'package:agent_forge/features/labs/cost/cost_model.dart';
import 'package:agent_forge/features/labs/debugger/challenges.dart';
import 'package:agent_forge/features/labs/debugger/lint.dart';
import 'package:agent_forge/features/labs/mcp/schema_builder.dart';
import 'package:agent_forge/features/labs/rag/chunking.dart';
import 'package:agent_forge/features/labs/rag/rag_docs.dart';
import 'package:flutter_test/flutter_test.dart';

LintResult lintChallenge(DebugChallenge c, String text) =>
    c.kind == ChallengeKind.prompt ? lintSystemPrompt(text) : lintToolSchema(text);

void main() {
  group('Lab 1 — debugger', () {
    test('every broken input fails and every reference passes', () {
      expect(debugChallenges.length, 8);
      for (final c in debugChallenges) {
        expect(lintChallenge(c, c.broken).passes, isFalse, reason: '${c.id} broken should fail');
        final ref = lintChallenge(c, c.reference);
        expect(ref.passes, isTrue, reason: '${c.id} reference: ${ref.diagnostics}');
      }
    });

    test('schema rules fire on the right defects', () {
      expect(lintToolSchema('{"name": "x",}').has('json.syntax'), isTrue);
      final s2 = lintToolSchema(debugChallenges.firstWhere((c) => c.id == 's2').broken);
      expect(s2.has('prop.type-missing'), isTrue);
      expect(s2.has('prop.array-items'), isTrue);
      expect(s2.has('schema.required-unknown'), isTrue);
      final s3 = lintToolSchema(debugChallenges.firstWhere((c) => c.id == 's3').broken);
      expect(s3.has('strict.additional-properties'), isTrue);
      expect(s3.has('strict.all-required'), isTrue);
      final s4 = lintToolSchema(debugChallenges.firstWhere((c) => c.id == 's4').broken);
      expect(s4.has('tool.name-invalid'), isTrue);
      expect(s4.has('prop.type-invalid'), isTrue);
      expect(s4.has('prop.enum-empty'), isTrue);
    });

    test('JSON syntax errors report a line number', () {
      final r = lintToolSchema('{\n  "name": "a",\n  \'type\': 1\n}');
      expect(r.diagnostics.single.line, 3);
    });

    test('prompt rules fire on the right defects', () {
      final p2 = lintSystemPrompt(debugChallenges.firstWhere((c) => c.id == 'p2').broken);
      expect(p2.has('prompt.secret'), isTrue);
      expect(p2.has('prompt.cache-breaker'), isTrue);
      final p3 = lintSystemPrompt(debugChallenges.firstWhere((c) => c.id == 'p3').broken);
      expect(p3.has('prompt.contradiction'), isTrue);
      expect(p3.has('prompt.shouting'), isTrue);
      final p4 = lintSystemPrompt(debugChallenges.firstWhere((c) => c.id == 'p4').broken);
      expect(p4.has('prompt.delimiters'), isTrue);
    });
  });

  group('Lab 2 — architecture selector', () {
    test('12 scenarios with reasoning for every option', () {
      expect(archScenarios.length, 12);
      expect(archScenarios.map((s) => s.id).toSet().length, 12);
      for (final s in archScenarios) {
        expect(s.why.keys.toSet(), Architecture.values.toSet(), reason: s.id);
        expect(s.acceptable.contains(s.best), isFalse, reason: s.id);
        expect(s.score(s.best), 2);
      }
      // Every architecture is the best answer at least once.
      expect(archScenarios.map((s) => s.best).toSet(), Architecture.values.toSet());
    });

    test('partial credit for defensible alternatives', () {
      final a2 = archScenarios.firstWhere((s) => s.id == 'a2');
      expect(a2.score(Architecture.singleAgent), 1);
      expect(a2.score(Architecture.workflow), 0);
    });
  });

  group('Lab 3 — cost model', () {
    const tier = ModelTier(id: 't', label: 'T', example: 'x', inputPerM: 2, outputPerM: 10);

    test('single uncached call = in × price + out × price', () {
      const inputs = CostInputs(
          systemTokens: 1000, userTokens: 0, outputTokensPerStep: 500, steps: 1, caching: false);
      final b = estimate(inputs, tier);
      expect(b.costPerRequest, closeTo(1000 * 2 / 1e6 + 500 * 10 / 1e6, 1e-12));
      expect(b.cacheSavings, 0);
    });

    test('agent loops grow input tokens linearly per step', () {
      const inputs = CostInputs(
          systemTokens: 1000, userTokens: 100, outputTokensPerStep: 200,
          toolResultTokensPerStep: 800, steps: 4, caching: false);
      final b = estimate(inputs, tier);
      expect(b.steps.map((s) => s.inputTokens), [1100, 2100, 3100, 4100]);
      expect(b.inputTokens, 10400);
    });

    test('caching makes multi-step runs much cheaper', () {
      const inputs = CostInputs(steps: 8, caching: true, cacheHitRate: 0.9);
      final b = estimate(inputs, modelTiers.first);
      expect(b.cacheSavings, greaterThan(0.4));
      expect(b.costPerMonth, closeTo(b.costPerRequest * inputs.requestsPerDay * 30, 1e-9));
    });

    test('inputs survive JSON round-trip', () {
      const i = CostInputs(steps: 3, caching: false, cacheHitRate: 0.5, requestsPerDay: 77);
      final back = CostInputs.fromJson(i.toJson());
      expect(back.steps, 3);
      expect(back.caching, isFalse);
      expect(back.cacheHitRate, 0.5);
      expect(back.requestsPerDay, 77);
    });

    test('formatting', () {
      expect(formatUsd(12345), '\$12k');
      expect(formatUsd(2.5), '\$2.50');
      expect(formatTokens(15300), '15.3k');
    });
  });

  group('Lab 4 — chunking & retrieval', () {
    final policy = ragDocs.first;

    test('fixed chunks respect size and overlap', () {
      final chunks = chunkDocument(policy.text, ChunkStrategy.fixed, size: 50, overlap: 10);
      expect(chunks.every((c) => c.words <= 50), isTrue);
      expect(chunks.first.overlapWords, 0);
      expect(chunks[1].overlapWords, 10);
      final w0 = chunks[0].text.split(' ');
      final w1 = chunks[1].text.split(' ');
      expect(w1.take(10), w0.skip(40));
    });

    test('recursive chunks never split inside a short paragraph', () {
      final chunks = chunkDocument(policy.text, ChunkStrategy.recursive, size: 120, overlap: 0);
      expect(chunks.any((c) => c.text.contains('Hotel rates are capped by city.') &&
          c.text.contains('showing the nightly rate.')), isTrue);
    });

    test('document-aware chunks carry their section path', () {
      final chunks = chunkDocument(policy.text, ChunkStrategy.documentAware, size: 120, overlap: 0);
      final contractors = chunks.firstWhere((c) => c.text.contains('Independent contractors'));
      expect(contractors.text, startsWith('Acme Travel & Expense Policy (2026) > Contractors'));
      expect(contractors.section, contains('Contractors'));
    });

    test('BM25 ranks the relevant chunk first', () {
      final chunks = chunkDocument(policy.text, ChunkStrategy.documentAware, size: 120, overlap: 0);
      final top = bm25('What is the hotel cap in Dubai?', chunks);
      expect(top.first.chunk.text, contains('180 USD per night'));
    });

    test('tiny chunks split evidence; structure-aware chunks keep it whole', () {
      for (final doc in ragDocs) {
        final tiny = evaluate(chunkDocument(doc.text, ChunkStrategy.fixed, size: 12, overlap: 0), doc.queries);
        final good = evaluate(
            chunkDocument(doc.text, ChunkStrategy.documentAware, size: 120, overlap: 20), doc.queries);
        expect(good.completeRate, greaterThanOrEqualTo(0.75), reason: doc.id);
        expect(good.completeRate, greaterThan(tiny.completeRate), reason: doc.id);
      }
    });

    test('bigger chunks cost more context per query', () {
      final small = evaluate(chunkDocument(policy.text, ChunkStrategy.recursive, size: 60, overlap: 0), policy.queries);
      final huge = evaluate(chunkDocument(policy.text, ChunkStrategy.recursive, size: 400, overlap: 0), policy.queries);
      expect(huge.avgContextTokens, greaterThan(small.avgContextTokens));
    });

    test('overlap larger than half the size is clamped so chunking terminates', () {
      final chunks = chunkDocument(policy.text, ChunkStrategy.fixed, size: 20, overlap: 50);
      expect(chunks.length, lessThan(200));
    });
  });

  group('Lab 5 — MCP schema builder', () {
    test('default spec is valid and generates parseable, lint-clean JSON', () {
      const spec = ToolSpec();
      expect(validateSpec(spec).passes, isTrue, reason: validateSpec(spec).diagnostics.toString());
      final json = jsonDecode(toolJsonString(spec)) as Map;
      expect(json['inputSchema']['required'], ['order_id']);
      expect(json['inputSchema']['properties']['detail']['enum'], ['summary', 'full']);
      expect(json['annotations']['readOnlyHint'], isTrue);
      expect(lintToolSchema(toolJsonString(spec)).errors, 0);
    });

    test('Python output: Literal enums, optional params last with None default', () {
      const spec = ToolSpec(params: [
        ParamSpec(name: 'limit', type: ParamType.integer, description: 'Max rows', required: false),
        ParamSpec(name: 'email', description: 'Customer email'),
        ParamSpec(name: 'tags', type: ParamType.stringList, description: 'Tags', required: false),
      ]);
      final py = fastMcpPython(spec);
      expect(py, contains('mcp = FastMCP("orders")'));
      expect(py, contains('def get_order_status('));
      final emailAt = py.indexOf('email:');
      expect(emailAt, lessThan(py.indexOf('limit:')), reason: 'required params first');
      expect(py, contains('limit: Annotated[int | None, Field(description="Max rows")] = None,'));
      expect(py, contains('tags: Annotated[list[str] | None'));
      expect(py, isNot(contains('Literal')));
      expect(fastMcpPython(const ToolSpec()), contains('Literal["summary", "full"]'));
    });

    test('invalid specs are reported', () {
      const bad = ToolSpec(name: 'Get Order', description: 'short', params: [
        ParamSpec(name: 'class', description: 'x'),
        ParamSpec(name: 'class', description: 'x'),
        ParamSpec(name: 'level', type: ParamType.enumeration, description: 'x'),
      ]);
      final r = validateSpec(bad);
      for (final rule in [
        'builder.tool-identifier',
        'builder.param-keyword',
        'builder.param-duplicate',
        'builder.enum-values',
        'tool.description-short',
      ]) {
        expect(r.has(rule), isTrue, reason: rule);
      }
      expect(r.diagnostics.where((d) => d.rule.startsWith('tool.name')), isEmpty,
          reason: 'bad name reported once');
    });

    test('spec survives JSON round-trip', () {
      const spec = ToolSpec();
      final back = ToolSpec.fromJson(jsonDecode(jsonEncode(spec.toJson())));
      expect(toolJsonString(back), toolJsonString(spec));
    });
  });

  group('Lab 6 — bug hunt', () {
    test('10 traces with valid questions', () {
      expect(bugTraces.length, 10);
      expect(bugTraces.map((b) => b.failureMode).toSet().length, 10);
      for (final b in bugTraces) {
        for (final q in [b.rootCause, b.fix]) {
          expect(q.options.length, 4, reason: b.id);
          expect(q.answer, inInclusiveRange(0, 3));
        }
        expect(b.steps.length, greaterThanOrEqualTo(4));
      }
    });

    test('display order is a stable permutation and varies the answer position', () {
      final positions = <int>{};
      for (final b in bugTraces) {
        final o = shuffledOrder('${b.id}-root', 4);
        expect(o.toSet(), {0, 1, 2, 3});
        expect(shuffledOrder('${b.id}-root', 4), o);
        positions.add(o.indexOf(b.rootCause.answer));
      }
      expect(positions.length, greaterThan(1));
    });
  });

  test('awardOnce pays XP only the first time', () {
    var p = const UserProgress().awardOnce('lab:b1', 20, 100);
    expect(p.xp, 20);
    p = p.awardOnce('lab:b1', 20, 101);
    expect(p.xp, 20);
    expect(p.streak, 2);
    expect(UserProgress.fromJson(p.toJson()).awarded, {'lab:b1'});
  });
}
