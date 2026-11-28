import '../../data/persistence/settings_repository.dart';

/// Personalised starting point from the onboarding answers.
class Recommendation {
  const Recommendation({required this.startLessonId, required this.projectIds, required this.plan});

  final String startLessonId;

  /// Portfolio projects to prioritise for the target role.
  final List<String> projectIds;

  /// Short human-readable plan.
  final List<String> plan;
}

Recommendation recommendFor(LearnerLevel level, TargetRole role) {
  final start = switch (level) {
    LearnerLevel.newcomer => 'm1-l1',
    LearnerLevel.developer => 'm1-l3',
    LearnerLevel.practitioner => 'm5-l2',
  };
  final projects = switch (role) {
    TargetRole.automationSpecialist => ['p1', 'p3', 'p5'],
    TargetRole.agentEngineer => ['p2', 'p4', 'p6'],
    TargetRole.freelancer => ['p1', 'p2', 'p5'],
  };
  final plan = <String>[
    switch (level) {
      LearnerLevel.newcomer => 'Start at Module 1 and do every knowledge check — the foundations pay off later.',
      LearnerLevel.developer =>
        'Skim tokens and model selection, then start at Structured Outputs (Module 1, lesson 3).',
      LearnerLevel.practitioner =>
        'Jump to MCP (Module 5) and agent frameworks; revisit RAG and evals via the labs.',
    },
    switch (role) {
      TargetRole.automationSpecialist =>
        'Prioritise Module 2 (n8n, Make, Zapier) and the Lead Engine, MCP Suite and Support Agent projects.',
      TargetRole.agentEngineer =>
        'Prioritise Modules 4–7 and the RAG Copilot, Research Graph and PR Review Agent projects.',
      TargetRole.freelancer =>
        'Prioritise Module 8 (pricing and positioning) and ship the Lead Engine, RAG Copilot and Support Agent as case studies.',
    },
    'Use the Labs weekly and run a mock interview once you finish Module 6.',
  ];
  return Recommendation(startLessonId: start, projectIds: projects, plan: plan);
}
