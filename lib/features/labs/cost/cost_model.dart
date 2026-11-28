/// Token & cost model behind the Token & Cost Estimator lab.
///
/// Models an agent run of N steps where every step re-sends the growing
/// conversation (system + user + previous outputs and tool results), with
/// optional prompt caching of the stable prefix and of the previous step.
library;

class ModelTier {
  const ModelTier({
    required this.id,
    required this.label,
    required this.example,
    required this.inputPerM,
    required this.outputPerM,
    this.cacheReadMultiplier = 0.1,
    this.cacheWriteMultiplier = 1.25,
  });

  final String id;
  final String label;
  final String example;

  /// USD per 1M input / output tokens.
  final double inputPerM;
  final double outputPerM;

  /// Cache reads/writes as a multiple of the base input price.
  final double cacheReadMultiplier;
  final double cacheWriteMultiplier;

  ModelTier copyWith({double? inputPerM, double? outputPerM}) => ModelTier(
        id: id,
        label: label,
        example: example,
        inputPerM: inputPerM ?? this.inputPerM,
        outputPerM: outputPerM ?? this.outputPerM,
        cacheReadMultiplier: cacheReadMultiplier,
        cacheWriteMultiplier: cacheWriteMultiplier,
      );
}

/// Reference list prices (USD per 1M tokens, Anthropic API, Nov 2026).
/// Prices change — the lab lets learners edit a custom tier.
const modelTiers = <ModelTier>[
  ModelTier(
    id: 'frontier',
    label: 'Frontier',
    example: 'Claude Opus 5.5',
    inputPerM: 4.00,
    outputPerM: 20.00,
    cacheReadMultiplier: 0.05, // $0.20 cache reads
  ),
  ModelTier(
    id: 'balanced',
    label: 'Balanced',
    example: 'Claude Sonnet 5.5',
    inputPerM: 2.00,
    outputPerM: 10.00,
    cacheReadMultiplier: 0.05, // $0.10 cache reads
  ),
  ModelTier(
    id: 'fast',
    label: 'Fast',
    example: 'Claude Haiku 5.5',
    inputPerM: 0.10,
    outputPerM: 0.50,
  ),
];

class CostInputs {
  const CostInputs({
    this.systemTokens = 3000,
    this.userTokens = 400,
    this.outputTokensPerStep = 350,
    this.toolResultTokensPerStep = 1200,
    this.steps = 6,
    this.requestsPerDay = 2000,
    this.caching = true,
    this.cacheHitRate = 0.9,
  });

  /// Stable prefix: system prompt + tool definitions.
  final int systemTokens;
  final int userTokens;
  final int outputTokensPerStep;

  /// Tool output appended to the conversation after each non-final step.
  final int toolResultTokensPerStep;

  /// Model calls per request (1 = single call; >1 = agent loop).
  final int steps;
  final int requestsPerDay;
  final bool caching;

  /// Share of requests whose stable prefix is already cached.
  final double cacheHitRate;

  CostInputs copyWith({
    int? systemTokens,
    int? userTokens,
    int? outputTokensPerStep,
    int? toolResultTokensPerStep,
    int? steps,
    int? requestsPerDay,
    bool? caching,
    double? cacheHitRate,
  }) =>
      CostInputs(
        systemTokens: systemTokens ?? this.systemTokens,
        userTokens: userTokens ?? this.userTokens,
        outputTokensPerStep: outputTokensPerStep ?? this.outputTokensPerStep,
        toolResultTokensPerStep: toolResultTokensPerStep ?? this.toolResultTokensPerStep,
        steps: steps ?? this.steps,
        requestsPerDay: requestsPerDay ?? this.requestsPerDay,
        caching: caching ?? this.caching,
        cacheHitRate: cacheHitRate ?? this.cacheHitRate,
      );

  Map<String, Object?> toJson() => {
        'sys': systemTokens,
        'user': userTokens,
        'out': outputTokensPerStep,
        'tool': toolResultTokensPerStep,
        'steps': steps,
        'rpd': requestsPerDay,
        'cache': caching,
        'hit': cacheHitRate,
      };

  factory CostInputs.fromJson(Object? j) {
    if (j is! Map) return const CostInputs();
    const d = CostInputs();
    int i(String k, int fb) => (j[k] as num?)?.toInt() ?? fb;
    return CostInputs(
      systemTokens: i('sys', d.systemTokens),
      userTokens: i('user', d.userTokens),
      outputTokensPerStep: i('out', d.outputTokensPerStep),
      toolResultTokensPerStep: i('tool', d.toolResultTokensPerStep),
      steps: i('steps', d.steps),
      requestsPerDay: i('rpd', d.requestsPerDay),
      caching: j['cache'] as bool? ?? d.caching,
      cacheHitRate: (j['hit'] as num?)?.toDouble() ?? d.cacheHitRate,
    );
  }
}

class StepCost {
  const StepCost({
    required this.inputTokens,
    required this.cachedTokens,
    required this.outputTokens,
    required this.cost,
  });

  final double inputTokens;
  final double cachedTokens;
  final int outputTokens;
  final double cost;
}

class CostBreakdown {
  const CostBreakdown({required this.steps, required this.uncachedCost, required this.requestsPerDay});

  final List<StepCost> steps;

  /// The same run priced with caching off — the baseline for savings.
  final double uncachedCost;
  final int requestsPerDay;

  double get inputTokens => steps.fold(0, (s, e) => s + e.inputTokens);
  double get cachedTokens => steps.fold(0, (s, e) => s + e.cachedTokens);
  int get outputTokens => steps.fold(0, (s, e) => s + e.outputTokens);
  double get costPerRequest => steps.fold(0, (s, e) => s + e.cost);
  double get costPerDay => costPerRequest * requestsPerDay;
  double get costPerMonth => costPerDay * 30;
  double get cacheSavings => uncachedCost <= 0 ? 0 : 1 - costPerRequest / uncachedCost;
}

/// Prices one request of [inputs] on [tier].
CostBreakdown estimate(CostInputs inputs, ModelTier tier) {
  List<StepCost> run({required bool caching}) {
    final steps = <StepCost>[];
    final grow = inputs.outputTokensPerStep + inputs.toolResultTokensPerStep;
    double previousContext = 0;
    for (var k = 1; k <= inputs.steps; k++) {
      final context = (inputs.systemTokens + inputs.userTokens + (k - 1) * grow).toDouble();
      double cached = 0;
      if (caching) {
        // Step 1 reuses the stable prefix from earlier requests (hit rate);
        // later steps reuse the whole previous step, written seconds ago.
        cached = k == 1 ? inputs.systemTokens * inputs.cacheHitRate : previousContext;
      }
      final fresh = context - cached;
      final inRate = tier.inputPerM / 1e6;
      final cost = cached * inRate * tier.cacheReadMultiplier +
          fresh * inRate * (caching ? tier.cacheWriteMultiplier : 1) +
          inputs.outputTokensPerStep * tier.outputPerM / 1e6;
      steps.add(StepCost(
        inputTokens: context,
        cachedTokens: cached,
        outputTokens: inputs.outputTokensPerStep,
        cost: cost,
      ));
      previousContext = context;
    }
    return steps;
  }

  final uncached = run(caching: false).fold<double>(0, (s, e) => s + e.cost);
  return CostBreakdown(
    steps: run(caching: inputs.caching),
    uncachedCost: uncached,
    requestsPerDay: inputs.requestsPerDay,
  );
}

String formatUsd(double v) {
  if (v >= 1000) return '\$${(v / 1000).toStringAsFixed(v >= 10000 ? 0 : 1)}k';
  if (v >= 1) return '\$${v.toStringAsFixed(2)}';
  if (v >= 0.01) return '\$${v.toStringAsFixed(3)}';
  return '\$${v.toStringAsFixed(5)}';
}

String formatTokens(double t) {
  if (t >= 1e6) return '${(t / 1e6).toStringAsFixed(1)}M';
  if (t >= 1e3) return '${(t / 1e3).toStringAsFixed(1)}k';
  return t.round().toString();
}
