import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/state/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../lab_catalog.dart';
import '../widgets/lab_widgets.dart';
import 'cost_model.dart';

/// Discrete stops for the requests/day slider (spans 4 orders of magnitude).
const _volumeStops = [10, 50, 100, 250, 500, 1000, 2000, 5000, 10000, 25000, 50000, 100000];

class CostScreen extends ConsumerWidget {
  const CostScreen({super.key});

  static const _inputsKey = 'cost.inputs';
  static const _tierKey = 'cost.tier';
  static const _customKey = 'cost.custom';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final values = ref.watch(labValuesProvider);
    final inputs = CostInputs.fromJson(values[_inputsKey]);
    final tierId = values[_tierKey] as String? ?? 'frontier';
    final customRaw = values[_customKey];
    final custom = ModelTier(
      id: 'custom',
      label: 'Custom',
      example: 'your prices',
      inputPerM: customRaw is Map ? (customRaw['in'] as num?)?.toDouble() ?? 1 : 1,
      outputPerM: customRaw is Map ? (customRaw['out'] as num?)?.toDouble() ?? 5 : 5,
    );
    final tiers = [...modelTiers, custom];
    final tier = tiers.firstWhere((t) => t.id == tierId, orElse: () => modelTiers.first);
    final b = estimate(inputs, tier);

    void set(CostInputs next) {
      ref.read(labValuesProvider.notifier).set(_inputsKey, next.toJson());
    }

    final t = Theme.of(context).textTheme;
    final volumeIndex = _volumeStops.indexWhere((v) => v >= inputs.requestsPerDay).clamp(0, _volumeStops.length - 1);

    return LabScaffold(
      title: 'Token & Cost Estimator',
      color: Lab.cost.color,
      intro: 'Every agent step re-sends the whole conversation, so cost grows with each tool call. '
          'Move the sliders to see how model tier, loop length and prompt caching change the bill. '
          'Prices are editable reference list prices (USD per 1M tokens).',
      children: [
        const LabSection('Model tier'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final m in tiers)
              ChoiceChip(
                label: Text(m.id == 'custom' ? 'Custom' : '${m.label} · ${m.example}'),
                selected: m.id == tier.id,
                onSelected: (_) => ref.read(labValuesProvider.notifier).set(_tierKey, m.id),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (tier.id == 'custom')
          _CustomPrices(
            tier: custom,
            onChanged: (i, o) => ref.read(labValuesProvider.notifier).set(_customKey, {'in': i, 'out': o}),
          )
        else
          Text(
            'Input \$${tier.inputPerM.toStringAsFixed(2)} · output \$${tier.outputPerM.toStringAsFixed(2)} '
            '· cache reads ${(tier.cacheReadMultiplier * 100).round()}% of input · writes '
            '${(tier.cacheWriteMultiplier * 100).round()}%',
            style: t.bodySmall,
          ),
        const SizedBox(height: 16),
        _ResultCard(b: b),
        const LabSection('Monthly cost by tier (same workload)'),
        _TierChart(inputs: inputs, tiers: tiers, selected: tier.id),
        LabSection('Input tokens per agent step', trailing: Text('cached vs fresh', style: t.labelSmall)),
        _StepChart(b: b),
        const LabSection('Workload'),
        LabeledSlider(
          label: 'System prompt + tool definitions',
          valueLabel: '${formatTokens(inputs.systemTokens.toDouble())} tok',
          value: inputs.systemTokens.toDouble(),
          min: 0,
          max: 20000,
          divisions: 80,
          onChanged: (v) => set(inputs.copyWith(systemTokens: v.round())),
        ),
        LabeledSlider(
          label: 'User message',
          valueLabel: '${formatTokens(inputs.userTokens.toDouble())} tok',
          value: inputs.userTokens.toDouble(),
          min: 0,
          max: 4000,
          divisions: 80,
          onChanged: (v) => set(inputs.copyWith(userTokens: v.round())),
        ),
        LabeledSlider(
          label: 'Output per step',
          valueLabel: '${formatTokens(inputs.outputTokensPerStep.toDouble())} tok',
          value: inputs.outputTokensPerStep.toDouble(),
          min: 50,
          max: 4000,
          divisions: 79,
          onChanged: (v) => set(inputs.copyWith(outputTokensPerStep: v.round())),
        ),
        LabeledSlider(
          label: 'Tool result per step',
          valueLabel: '${formatTokens(inputs.toolResultTokensPerStep.toDouble())} tok',
          help: 'Lean tools (filtered, paginated results) are the biggest lever in agent loops.',
          value: inputs.toolResultTokensPerStep.toDouble(),
          min: 0,
          max: 20000,
          divisions: 80,
          onChanged: (v) => set(inputs.copyWith(toolResultTokensPerStep: v.round())),
        ),
        LabeledSlider(
          label: 'Model calls per request',
          valueLabel: inputs.steps == 1 ? '1 (single call)' : '${inputs.steps} steps',
          value: inputs.steps.toDouble(),
          min: 1,
          max: 20,
          divisions: 19,
          onChanged: (v) => set(inputs.copyWith(steps: v.round())),
        ),
        LabeledSlider(
          label: 'Requests per day',
          valueLabel: _volumeStops[volumeIndex].toString(),
          value: volumeIndex.toDouble(),
          min: 0,
          max: (_volumeStops.length - 1).toDouble(),
          divisions: _volumeStops.length - 1,
          onChanged: (v) => set(inputs.copyWith(requestsPerDay: _volumeStops[v.round()])),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Prompt caching'),
          subtitle: const Text('Reuse the stable prefix across requests and each step within a run'),
          value: inputs.caching,
          onChanged: (v) => set(inputs.copyWith(caching: v)),
        ),
        if (inputs.caching)
          LabeledSlider(
            label: 'Prefix cache hit rate',
            valueLabel: '${(inputs.cacheHitRate * 100).round()}%',
            help: 'Low traffic lets caches expire between requests; steady traffic keeps them warm.',
            value: inputs.cacheHitRate,
            min: 0,
            max: 1,
            divisions: 20,
            onChanged: (v) => set(inputs.copyWith(cacheHitRate: v)),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => set(const CostInputs()),
          icon: const Icon(Icons.restart_alt),
          label: const Text('Reset workload'),
        ),
      ],
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.b});

  final CostBreakdown b;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    Widget metric(String label, String value, {Color? color}) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: AppTypography.mono(size: 18, weight: FontWeight.w700, color: color)),
              ),
              Text(label, style: t.bodySmall),
            ],
          ),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              metric('per request', formatUsd(b.costPerRequest)),
              metric('per day', formatUsd(b.costPerDay)),
              metric('per month', formatUsd(b.costPerMonth), color: AppColors.amber),
            ]),
            const Divider(height: 24),
            Row(children: [
              metric('input tok / req', formatTokens(b.inputTokens)),
              metric('cached', formatTokens(b.cachedTokens)),
              metric('output tok / req', formatTokens(b.outputTokens.toDouble())),
            ]),
            if (b.cacheSavings > 0) ...[
              const SizedBox(height: 12),
              Text(
                'Caching saves ${(b.cacheSavings * 100).round()}% '
                '(${formatUsd((b.uncachedCost - b.costPerRequest) * b.requestsPerDay * 30)}/month).',
                style: t.bodyMedium?.copyWith(color: AppColors.emerald),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TierChart extends StatelessWidget {
  const _TierChart({required this.inputs, required this.tiers, required this.selected});

  final CostInputs inputs;
  final List<ModelTier> tiers;
  final String selected;

  @override
  Widget build(BuildContext context) {
    final costs = [for (final m in tiers) estimate(inputs, m).costPerMonth];
    final maxY = math.max(costs.reduce(math.max), 1.0) * 1.25;
    final muted = context.forge.textMuted;
    return SizedBox(
      height: 190,
      child: BarChart(
        BarChartData(
          maxY: maxY,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          barTouchData: BarTouchData(enabled: false),
          titlesData: FlTitlesData(
            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                getTitlesWidget: (v, meta) => SideTitleWidget(
                  meta: meta,
                  child: Text(formatUsd(costs[v.toInt()]),
                      style: AppTypography.mono(size: 10.5, weight: FontWeight.w700)),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                getTitlesWidget: (v, meta) => SideTitleWidget(
                  meta: meta,
                  child: Text(tiers[v.toInt()].label,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(color: muted)),
                ),
              ),
            ),
          ),
          barGroups: [
            for (final (i, m) in tiers.indexed)
              BarChartGroupData(x: i, barRods: [
                BarChartRodData(
                  toY: costs[i],
                  width: 30,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                  color: m.id == selected ? AppColors.amber : AppColors.indigo.withValues(alpha: 0.55),
                ),
              ]),
          ],
        ),
      ),
    );
  }
}

class _StepChart extends StatelessWidget {
  const _StepChart({required this.b});

  final CostBreakdown b;

  @override
  Widget build(BuildContext context) {
    final maxY = b.steps.map((s) => s.inputTokens).fold<double>(1, math.max) * 1.1;
    final muted = context.forge.textMuted;
    return SizedBox(
      height: 170,
      child: BarChart(
        BarChartData(
          maxY: maxY,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          barTouchData: BarTouchData(enabled: false),
          titlesData: FlTitlesData(
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                interval: maxY / 2,
                getTitlesWidget: (v, meta) => SideTitleWidget(
                  meta: meta,
                  child: Text(formatTokens(v), style: TextStyle(fontSize: 10, color: muted)),
                ),
              ),
            ),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 20,
                getTitlesWidget: (v, meta) => SideTitleWidget(
                  meta: meta,
                  child: Text('${v.toInt() + 1}', style: TextStyle(fontSize: 10, color: muted)),
                ),
              ),
            ),
          ),
          barGroups: [
            for (final (i, s) in b.steps.indexed)
              BarChartGroupData(x: i, barRods: [
                BarChartRodData(
                  toY: s.inputTokens,
                  width: b.steps.length > 12 ? 8 : 14,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                  rodStackItems: [
                    BarChartRodStackItem(0, s.cachedTokens, AppColors.emerald),
                    BarChartRodStackItem(s.cachedTokens, s.inputTokens, AppColors.indigo),
                  ],
                ),
              ]),
          ],
        ),
      ),
    );
  }
}

class _CustomPrices extends StatefulWidget {
  const _CustomPrices({required this.tier, required this.onChanged});

  final ModelTier tier;
  final void Function(double input, double output) onChanged;

  @override
  State<_CustomPrices> createState() => _CustomPricesState();
}

class _CustomPricesState extends State<_CustomPrices> {
  late final _in = TextEditingController(text: widget.tier.inputPerM.toString());
  late final _out = TextEditingController(text: widget.tier.outputPerM.toString());

  @override
  void dispose() {
    _in.dispose();
    _out.dispose();
    super.dispose();
  }

  void _emit() {
    final i = double.tryParse(_in.text);
    final o = double.tryParse(_out.text);
    if (i != null && o != null && i >= 0 && o >= 0) widget.onChanged(i, o);
  }

  @override
  Widget build(BuildContext context) {
    InputDecoration deco(String label) => InputDecoration(labelText: label, prefixText: '\$ ');
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _in,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: deco('Input / 1M'),
            onChanged: (_) => _emit(),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TextField(
            controller: _out,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: deco('Output / 1M'),
            onChanged: (_) => _emit(),
          ),
        ),
      ],
    );
  }
}
