enum InterviewCategory {
  llmRag('LLM & RAG Fundamentals', 'LLM & RAG'),
  frameworks('Agent Frameworks & MCP', 'Frameworks'),
  production('Production, Evals & Security', 'Production'),
  automation('Automation & Business ROI', 'Automation');

  const InterviewCategory(this.label, this.short);
  final String label;
  final String short;
}

enum Difficulty {
  easy('Easy'),
  medium('Medium'),
  hard('Hard');

  const Difficulty(this.label);
  final String label;
}

class InterviewQuestion {
  const InterviewQuestion({
    required this.id,
    required this.category,
    required this.difficulty,
    required this.question,
    required this.answer,
    required this.deepDive,
    required this.testing,
  });

  /// Stable id; also the flashcard id for spaced repetition.
  final String id;
  final InterviewCategory category;
  final Difficulty difficulty;
  final String question;

  /// What to say in the first 30 seconds.
  final String answer;
  final String deepDive;

  /// What the interviewer is really probing for.
  final String testing;
}
