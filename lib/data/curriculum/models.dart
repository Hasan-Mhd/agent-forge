/// Immutable curriculum content types. All content is authored in Dart const
/// data (lib/data/curriculum/module_0X.dart) so it ships offline and is
/// type-checked at compile time.
library;

/// The radar axis a module feeds. One axis per module.
enum SkillAxis {
  foundations('LLM Foundations', 'LLM'),
  automation('Automation', 'Auto'),
  prompting('Prompt & Context', 'Prompt'),
  rag('RAG & Memory', 'RAG'),
  tools('Tools & MCP', 'MCP'),
  agents('Agent Design', 'Agents'),
  production('Evals & Security', 'Prod'),
  deployment('Deploy & Business', 'Ship');

  const SkillAxis(this.label, this.shortLabel);
  final String label;
  final String shortLabel;
}

enum Level { beginner, intermediate, advanced }

extension LevelLabel on Level {
  String get label => switch (this) {
        Level.beginner => 'Beginner',
        Level.intermediate => 'Intermediate',
        Level.advanced => 'Advanced',
      };
}

class CurriculumModule {
  const CurriculumModule({
    required this.number,
    required this.id,
    required this.title,
    required this.tagline,
    required this.summary,
    required this.axis,
    required this.level,
    required this.outcomes,
    required this.lessons,
  });

  final int number;
  final String id;
  final String title;
  final String tagline;
  final String summary;
  final SkillAxis axis;
  final Level level;

  /// What the learner can do after finishing the module.
  final List<String> outcomes;
  final List<Lesson> lessons;

  int get totalMinutes => lessons.fold(0, (s, l) => s + l.minutes);
  int get totalXp => lessons.fold(0, (s, l) => s + l.xp);
}

class Lesson {
  const Lesson({
    required this.id,
    required this.title,
    required this.summary,
    required this.minutes,
    required this.xp,
    required this.concept,
    required this.flow,
    required this.code,
    required this.pitfalls,
    required this.takeaways,
    required this.quiz,
  });

  /// Stable id, e.g. `m1-l3`. Persisted progress is keyed by this.
  final String id;
  final String title;
  final String summary;
  final int minutes;
  final int xp;

  /// Core concept, GitHub-flavoured Markdown.
  final String concept;

  /// Visual architecture flow rendered in a monospace card.
  final FlowDiagram flow;

  /// One or more copyable code / config samples.
  final List<CodeSample> code;
  final List<String> pitfalls;
  final List<String> takeaways;

  /// Exactly three knowledge-check questions.
  final List<QuizQuestion> quiz;
}

class FlowDiagram {
  const FlowDiagram({required this.title, required this.diagram, this.caption});

  final String title;

  /// ASCII diagram. Lines are kept ≤ 46 columns so they fit a 320 dp screen
  /// at the reader's code font size without wrapping.
  final String diagram;
  final String? caption;
}

class CodeSample {
  const CodeSample({
    required this.title,
    required this.language,
    required this.code,
    this.filename,
    this.note,
  });

  final String title;

  /// highlight.js language id: python, json, yaml, bash, typescript, dockerfile…
  final String language;
  final String code;
  final String? filename;
  final String? note;
}

class QuizQuestion {
  const QuizQuestion({
    required this.prompt,
    required this.options,
    required this.answer,
    required this.explanation,
  });

  final String prompt;
  final List<String> options;

  /// Index into [options] of the correct answer.
  final int answer;
  final String explanation;
}
