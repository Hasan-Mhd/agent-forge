import 'dart:math' as math;

import '../../../data/curriculum/curriculum.dart';
import '../../labs/architecture/scenarios.dart';
import '../../labs/bughunt/traces.dart';
import '../data/qa_models.dart';

/// Question styles mixed into a mock interview.
enum MockKind {
  conceptual('Conceptual'),
  debugging('Debugging'),
  architecture('Architecture');

  const MockKind(this.label);
  final String label;
}

class MockQuestion {
  const MockQuestion({
    required this.id,
    required this.kind,
    required this.category,
    required this.prompt,
    required this.options,
    required this.answer,
    required this.explanation,
  });

  final String id;
  final MockKind kind;
  final InterviewCategory category;
  final String prompt;
  final List<String> options;
  final int answer;
  final String explanation;
}

/// Curriculum module → interview category for conceptual questions.
InterviewCategory categoryForModule(int module) => switch (module) {
      1 || 3 || 4 => InterviewCategory.llmRag,
      5 || 6 => InterviewCategory.frameworks,
      7 => InterviewCategory.production,
      _ => InterviewCategory.automation, // 2, 8
    };

/// Every available mock question, drawn from lesson knowledge checks (conceptual),
/// Bug Hunt traces (debugging) and architecture scenarios (architecture).
final List<MockQuestion> mockPool = [
  for (final m in Curriculum.modules)
    for (final l in m.lessons)
      for (final (i, q) in l.quiz.indexed)
        MockQuestion(
          id: '${l.id}-q$i',
          kind: MockKind.conceptual,
          category: categoryForModule(m.number),
          prompt: q.prompt,
          options: q.options,
          answer: q.answer,
          explanation: q.explanation,
        ),
  for (final b in bugTraces)
    MockQuestion(
      id: 'bug-${b.id}',
      kind: MockKind.debugging,
      category: InterviewCategory.production,
      prompt: '${b.setup}\n\nTrace: ${b.steps.map((s) => s.content).join(' → ')}\n\nWhat is the root cause?',
      options: b.rootCause.options,
      answer: b.rootCause.answer,
      explanation: b.rootCause.explanation,
    ),
  for (final s in archScenarios)
    MockQuestion(
      id: 'arch-${s.id}',
      kind: MockKind.architecture,
      category: s.best == Architecture.workflow ? InterviewCategory.automation : InterviewCategory.frameworks,
      prompt: '${s.title}: ${s.brief}\nConstraints: ${s.constraints.join(' · ')}.\n\nWhich architecture fits best?',
      options: [for (final a in Architecture.values) a.label],
      answer: Architecture.values.indexOf(s.best),
      explanation: s.why[s.best]!,
    ),
];

/// A 10-question session: 5 conceptual (covering every category), 3 debugging
/// and 2 architecture, shuffled. Option order is shuffled too.
List<MockQuestion> buildSession(math.Random rng) {
  List<MockQuestion> pick(Iterable<MockQuestion> from, int n) => (from.toList()..shuffle(rng)).take(n).toList();

  final conceptual = <MockQuestion>[];
  for (final c in InterviewCategory.values) {
    conceptual.addAll(pick(mockPool.where((q) => q.kind == MockKind.conceptual && q.category == c), 1));
  }
  conceptual.addAll(pick(
    mockPool.where((q) => q.kind == MockKind.conceptual && !conceptual.contains(q)),
    5 - conceptual.length,
  ));
  final session = [
    ...conceptual,
    ...pick(mockPool.where((q) => q.kind == MockKind.debugging), 3),
    ...pick(mockPool.where((q) => q.kind == MockKind.architecture), 2),
  ]..shuffle(rng);

  return [
    for (final q in session)
      () {
        final order = List<int>.generate(q.options.length, (i) => i)..shuffle(rng);
        return MockQuestion(
          id: q.id,
          kind: q.kind,
          category: q.category,
          prompt: q.prompt,
          options: [for (final i in order) q.options[i]],
          answer: order.indexOf(q.answer),
          explanation: q.explanation,
        );
      }(),
  ];
}

class MockResult {
  const MockResult(this.questions, this.answers, {required this.secondsUsed});

  final List<MockQuestion> questions;

  /// Picked option per question; null = timed out / skipped.
  final List<int?> answers;
  final int secondsUsed;

  int get correct => [for (final (i, q) in questions.indexed) if (answers[i] == q.answer) 1].length;

  /// Readiness 0..100: accuracy, with a small bonus for finishing quickly
  /// (≤ 5 % of the score), so speed never outweighs correctness.
  int get readiness {
    final accuracy = correct / questions.length;
    final limit = questions.length * MockConfig.secondsPerQuestion;
    final speed = (1 - secondsUsed / limit).clamp(0.0, 1.0);
    return ((accuracy * 0.95 + (accuracy > 0 ? speed * 0.05 : 0)) * 100).round();
  }

  /// Accuracy per category among the categories that appeared.
  Map<InterviewCategory, double> byCategory() {
    final totals = <InterviewCategory, (int, int)>{};
    for (final (i, q) in questions.indexed) {
      final (ok, n) = totals[q.category] ?? (0, 0);
      totals[q.category] = (ok + (answers[i] == q.answer ? 1 : 0), n + 1);
    }
    return totals.map((k, v) => MapEntry(k, v.$1 / v.$2));
  }

  Map<MockKind, double> byKind() {
    final totals = <MockKind, (int, int)>{};
    for (final (i, q) in questions.indexed) {
      final (ok, n) = totals[q.kind] ?? (0, 0);
      totals[q.kind] = (ok + (answers[i] == q.answer ? 1 : 0), n + 1);
    }
    return totals.map((k, v) => MapEntry(k, v.$1 / v.$2));
  }

  /// Categories under 60 % — what to study next.
  List<InterviewCategory> get weakAreas =>
      [for (final e in byCategory().entries) if (e.value < 0.6) e.key];

  String get verdict => switch (readiness) {
        >= 85 => 'Interview-ready',
        >= 70 => 'Almost there',
        >= 50 => 'Building foundations',
        _ => 'Keep studying',
      };

  Map<String, Object?> toSummaryJson(int epochDay) => {
        'day': epochDay,
        'score': readiness,
        'correct': correct,
        'total': questions.length,
        'weak': [for (final w in weakAreas) w.name],
      };
}

abstract final class MockConfig {
  static const questions = 10;
  static const secondsPerQuestion = 75;
}
