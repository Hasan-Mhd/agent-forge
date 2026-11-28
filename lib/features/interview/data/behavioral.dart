class BehavioralQuestion {
  const BehavioralQuestion({required this.id, required this.question, required this.assesses, required this.tip});

  final String id;
  final String question;

  /// The competency behind the question.
  final String assesses;

  /// What a strong story includes.
  final String tip;
}

const behavioralQuestions = <BehavioralQuestion>[
  BehavioralQuestion(
    id: 'b1',
    question: 'Tell me about an AI feature you shipped that didn\'t work as expected in production.',
    assesses: 'Ownership, debugging, learning from failure',
    tip: 'Name the metric that revealed the problem, how you localised it (traces, evals), the fix, and the guardrail you added so it can\'t recur.',
  ),
  BehavioralQuestion(
    id: 'b2',
    question: 'Describe a time you chose a simpler solution over a more impressive one.',
    assesses: 'Judgement, pragmatism, cost awareness',
    tip: 'Contrast the options (e.g. multi-agent vs workflow), the evidence you used to decide, and the business result of keeping it simple.',
  ),
  BehavioralQuestion(
    id: 'b3',
    question: 'Tell me about a time you had to explain an AI system\'s limitations to a non-technical stakeholder.',
    assesses: 'Communication, expectation management',
    tip: 'Show how you translated probabilistic behaviour into business terms (error rates, review steps) and what decision they could make as a result.',
  ),
  BehavioralQuestion(
    id: 'b4',
    question: 'Describe a project where requirements were vague. How did you get to a clear definition of done?',
    assesses: 'Scoping, stakeholder alignment',
    tip: 'Mention turning goals into measurable acceptance criteria — an agreed test set and thresholds — and how that unblocked delivery.',
  ),
  BehavioralQuestion(
    id: 'b5',
    question: 'Tell me about a time you found and fixed a security or privacy risk.',
    assesses: 'Security mindset, initiative',
    tip: 'Describe the threat (prompt injection, PII leak, over-broad credentials), how you found it, the layered fix and how you verified it.',
  ),
  BehavioralQuestion(
    id: 'b6',
    question: 'Describe a time you significantly reduced cost or latency of a system.',
    assesses: 'Optimisation, measurement',
    tip: 'Give before/after numbers, how you profiled first, the levers you used (caching, routing, smaller outputs) and any quality trade-off you checked with evals.',
  ),
  BehavioralQuestion(
    id: 'b7',
    question: 'Tell me about a disagreement with a teammate or client about a technical approach.',
    assesses: 'Collaboration, influence',
    tip: 'Show you sought data (a quick prototype or eval) instead of arguing opinions, and how you committed to the outcome.',
  ),
  BehavioralQuestion(
    id: 'b8',
    question: 'Describe how you learned a new framework or technology quickly to deliver something.',
    assesses: 'Learning agility',
    tip: 'Explain your learning loop (docs, small spike, tests), how you managed risk while learning, and what you shipped.',
  ),
  BehavioralQuestion(
    id: 'b9',
    question: 'Tell me about a time you automated a process that people were attached to doing manually.',
    assesses: 'Change management, empathy',
    tip: 'Cover how you involved the people affected, added human-in-the-loop steps to build trust, and measured adoption and impact.',
  ),
  BehavioralQuestion(
    id: 'b10',
    question: 'What is the project you are most proud of, and what would you do differently?',
    assesses: 'Depth, reflection',
    tip: 'Pick a portfolio project with real metrics, explain the hardest technical decision, and give a specific, credible improvement.',
  ),
];
