import 'dart:math' as math;

import 'package:agent_forge/features/interview/data/behavioral.dart';
import 'package:agent_forge/features/interview/data/qa_bank.dart';
import 'package:agent_forge/features/interview/data/system_design.dart';
import 'package:agent_forge/features/interview/mock/mock_interview.dart';
import 'package:agent_forge/features/projects/data/projects.dart';
import 'package:agent_forge/features/projects/readme_generator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('portfolio projects', () {
    test('6 complete projects with unique milestone ids', () {
      expect(portfolioProjects.length, 6);
      expect(portfolioProjects.map((p) => p.number), [1, 2, 3, 4, 5, 6]);
      for (final p in portfolioProjects) {
        expect(p.resumeBullets.length, 3, reason: p.id);
        expect(p.milestones.length, greaterThanOrEqualTo(8), reason: p.id);
        expect(p.milestones.map((m) => m.id).toSet().length, p.milestones.length, reason: p.id);
        expect(p.architecture.length, greaterThanOrEqualTo(4), reason: p.id);
        expect(p.snippets, isNotEmpty, reason: p.id);
        expect(p.demoChecklist.length, greaterThanOrEqualTo(4), reason: p.id);
        expect(p.metrics.length, greaterThanOrEqualTo(3), reason: p.id);
        expect(p.stack.length, greaterThanOrEqualTo(4), reason: p.id);
        expect(p.roi.length, greaterThan(150), reason: p.id);
        expect(p.architecture.first.edge, isNull, reason: 'first layer has no incoming edge');
      }
    });

    test('no placeholder text in project content', () {
      final bad = RegExp(r'[Ll]orem|TODO|TBD|\\\$');
      for (final p in portfolioProjects) {
        final text = [
          p.roi, p.problem, p.folderTree, ...p.features, ...p.resumeBullets, ...p.demoChecklist,
          ...p.milestones.map((m) => m.detail), ...p.snippets.map((s) => s.code),
        ].join('\n');
        expect(bad.hasMatch(text), isFalse, reason: '${p.id}: ${bad.firstMatch(text)?.group(0)}');
      }
    });
  });

  group('README generator', () {
    final p = portfolioProjects[1];

    test('contains every section and a mermaid diagram', () {
      final md = generateReadme(p);
      for (final h in [
        '# ${p.title}', '## Why this exists', '## Features', '## Architecture', '```mermaid',
        '## Project structure', '## Getting started', '### Configuration', '## Evaluation', '## Roadmap',
      ]) {
        expect(md, contains(h), reason: h);
      }
      for (final m in p.metrics) {
        expect(md, contains(m.name));
      }
      expect(md, isNot(contains('git clone')), reason: 'no clone line without a repo URL');
      expect(md, contains('cd ${projectSlug(p)}'));
    });

    test('uses the repo URL and checked milestones', () {
      final md = generateReadme(p,
          repoUrl: 'https://github.com/ana/policy-copilot.git', done: {p.milestones.first.id});
      expect(md, contains('git clone https://github.com/ana/policy-copilot.git'));
      expect(md, contains('cd policy-copilot'));
      expect(md, contains('- [x] ${p.milestones.first.title}'));
      expect(md, contains('- [ ] ${p.milestones.last.title}'));
    });

    test('mermaid connects consecutive layers with edge labels', () {
      final m = mermaidDiagram(portfolioProjects.first);
      expect(m, startsWith('flowchart TD'));
      expect(m, contains('n0_0 -->|lead JSON| n1_0'));
      expect(m, isNot(contains('"Web form / Typeform"]"')));
    });

    test('slugs', () {
      expect(projectSlug(portfolioProjects[2]), 'custom-multi-tool-mcp-server-suite');
      expect(projectSlug(portfolioProjects[1]), 'enterprise-policy-and-support-agentic-rag-copilot');
    });
  });

  group('interview content', () {
    test('64 Q&A, 16 per category, unique ids, all fields present', () {
      expect(qaBank.length, 64);
      expect(qaBank.map((q) => q.id).toSet().length, 64);
      for (final c in InterviewCategory.values) {
        expect(qaBank.where((q) => q.category == c).length, 16, reason: c.name);
      }
      for (final q in qaBank) {
        expect(q.answer.length, greaterThan(80), reason: q.id);
        expect(q.deepDive.length, greaterThan(150), reason: q.id);
        expect(q.testing, isNotEmpty, reason: q.id);
      }
      expect(Difficulty.values.every((d) => qaBank.any((q) => q.difficulty == d)), isTrue);
    });

    test('8 system design cases with every section', () {
      expect(designCases.length, 8);
      for (final c in designCases) {
        expect(c.functional, isNotEmpty);
        expect(c.nonFunctional, isNotEmpty);
        expect(c.architecture.length, greaterThanOrEqualTo(4), reason: c.id);
        expect(c.components.length, greaterThanOrEqualTo(3), reason: c.id);
        expect(c.bottlenecks, isNotEmpty);
        expect(c.evals, isNotEmpty);
        expect(c.tradeoffs, isNotEmpty);
        expect(c.followUps, isNotEmpty);
      }
    });

    test('10 behavioral questions', () {
      expect(behavioralQuestions.length, 10);
      expect(behavioralQuestions.map((b) => b.id).toSet().length, 10);
    });
  });

  group('mock interview', () {
    test('pool mixes all kinds and categories', () {
      expect(mockPool.length, 90 + 10 + 12);
      for (final k in MockKind.values) {
        expect(mockPool.any((q) => q.kind == k), isTrue);
      }
    });

    test('session: 10 questions, 5/3/2 mix, all categories, options reshuffled consistently', () {
      for (var seed = 0; seed < 25; seed++) {
        final s = buildSession(math.Random(seed));
        expect(s.length, MockConfig.questions);
        expect(s.where((q) => q.kind == MockKind.conceptual).length, 5);
        expect(s.where((q) => q.kind == MockKind.debugging).length, 3);
        expect(s.where((q) => q.kind == MockKind.architecture).length, 2);
        expect(s.map((q) => q.id).toSet().length, 10);
        expect(s.map((q) => q.category).toSet(), InterviewCategory.values.toSet());
        for (final q in s) {
          final original = mockPool.firstWhere((p) => p.id == q.id);
          expect(q.options[q.answer], original.options[original.answer]);
        }
      }
    });

    test('scoring, weak areas and verdicts', () {
      final s = buildSession(math.Random(7));
      final perfect = MockResult(s, [for (final q in s) q.answer], secondsUsed: 300);
      expect(perfect.correct, 10);
      expect(perfect.readiness, greaterThanOrEqualTo(95));
      expect(perfect.weakAreas, isEmpty);
      expect(perfect.verdict, 'Interview-ready');

      final none = MockResult(s, List.filled(10, null), secondsUsed: 750);
      expect(none.readiness, 0);
      expect(none.weakAreas.toSet(), s.map((q) => q.category).toSet());

      final half = MockResult(s, [for (final (i, q) in s.indexed) i.isEven ? q.answer : null],
          secondsUsed: 750);
      expect(half.readiness, closeTo(48, 1));
      expect(half.byKind().keys.toSet(), MockKind.values.toSet());
    });
  });
}
