import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/state/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/widgets.dart';
import '../lab_catalog.dart';
import '../widgets/lab_widgets.dart';
import 'scenarios.dart';

/// Scenario-by-scenario architecture quiz. Picks lock once made and are saved
/// under `arch.picks`; "Start over" clears them (awarded XP is kept).
class ArchitectureScreen extends ConsumerStatefulWidget {
  const ArchitectureScreen({super.key});

  @override
  ConsumerState<ArchitectureScreen> createState() => _ArchitectureScreenState();
}

class _ArchitectureScreenState extends ConsumerState<ArchitectureScreen> {
  static const _picksKey = 'arch.picks';
  int _index = 0;

  Map<String, Architecture> _picks() {
    final raw = ref.watch(labValuesProvider)[_picksKey];
    if (raw is! Map) return {};
    return {
      for (final e in raw.entries)
        e.key.toString(): Architecture.values.firstWhere((a) => a.name == e.value,
            orElse: () => Architecture.workflow),
    };
  }

  void _pick(ArchScenario s, Architecture a) {
    final current = {for (final e in _picks().entries) e.key: e.value.name, s.id: a.name};
    ref.read(labValuesProvider.notifier).set(_picksKey, current);
    final notifier = ref.read(progressProvider.notifier);
    if (s.score(a) == 2) {
      showXpSnack(context, 'Best architecture', notifier.awardOnce(LabXp.archKey(s.id), LabXp.architecture));
    } else {
      notifier.registerActivity();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(s.score(a) == 1 ? 'Defensible — 1 of 2 points' : 'Not the best fit — read why below'),
        ));
    }
  }

  void _restart() {
    ref.read(labValuesProvider.notifier).set(_picksKey, <String, String>{});
    setState(() => _index = 0);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final picks = _picks();
    final total = picks.entries.fold<int>(0, (sum, e) {
      final s = archScenarios.where((s) => s.id == e.key);
      return sum + (s.isEmpty ? 0 : s.first.score(e.value));
    });
    final done = picks.length == archScenarios.length;
    final s = archScenarios[_index];
    final pick = picks[s.id];

    return LabScaffold(
      title: 'Architecture Selector',
      color: Lab.architecture.color,
      intro: 'Read the business problem and its constraints, then choose the simplest architecture that '
          'meets them. Best answer = 2 points, defensible alternative = 1.',
      actions: [
        IconButton(tooltip: 'Start over', icon: const Icon(Icons.restart_alt), onPressed: _restart),
      ],
      children: [
        Row(
          children: [
            Pill('Score $total/${archScenarios.length * 2}', color: AppColors.emerald, icon: Icons.scoreboard_outlined),
            const SizedBox(width: 8),
            Pill('${picks.length}/${archScenarios.length} answered', color: Lab.architecture.color),
          ],
        ),
        const SizedBox(height: 12),
        _ScenarioDots(
          index: _index,
          picks: picks,
          onTap: (i) => setState(() => _index = i),
        ),
        if (done) ...[
          const SizedBox(height: 12),
          SuccessBanner(
            title: 'All 12 scenarios answered — $total/24',
            body: total >= 20
                ? 'Architect-level judgment. Review any scenario by tapping its dot.'
                : 'Revisit the red and amber dots and read the reasoning for each option.',
          ),
        ],
        const SizedBox(height: 16),
        Text('SCENARIO ${_index + 1} OF ${archScenarios.length}',
            style: t.labelSmall?.copyWith(color: Lab.architecture.color, letterSpacing: 1.1)),
        const SizedBox(height: 4),
        Text(s.title, style: t.headlineSmall),
        const SizedBox(height: 8),
        Text(s.brief, style: t.bodyMedium),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final c in s.constraints) Pill(c, color: AppColors.sky, icon: Icons.rule)],
        ),
        const LabSection('Your architecture'),
        for (final a in Architecture.values)
          _OptionCard(
            arch: a,
            scenario: s,
            picked: pick,
            onTap: pick == null ? () => _pick(s, a) : null,
          ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _index == 0 ? null : () => setState(() => _index--),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Previous'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: _index == archScenarios.length - 1 ? null : () => setState(() => _index++),
                icon: const Icon(Icons.arrow_forward),
                label: const Text('Next'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ScenarioDots extends StatelessWidget {
  const _ScenarioDots({required this.index, required this.picks, required this.onTap});

  final int index;
  final Map<String, Architecture> picks;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final (i, s) in archScenarios.indexed)
          Builder(builder: (context) {
            final p = picks[s.id];
            final color = p == null
                ? context.forge.surfaceHigh
                : switch (s.score(p)) {
                    2 => AppColors.emerald,
                    1 => AppColors.amber,
                    _ => AppColors.rose,
                  };
            return Semantics(
              button: true,
              label: 'Scenario ${i + 1}',
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => onTap(i),
                child: Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: p == null ? 1 : 0.25),
                    border: Border.all(
                      color: i == index ? AppColors.indigo : Colors.transparent,
                      width: 2,
                    ),
                  ),
                  child: Text('${i + 1}', style: Theme.of(context).textTheme.labelMedium),
                ),
              ),
            );
          }),
      ],
    );
  }
}

class _OptionCard extends StatelessWidget {
  const _OptionCard({required this.arch, required this.scenario, required this.picked, this.onTap});

  final Architecture arch;
  final ArchScenario scenario;
  final Architecture? picked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final revealed = picked != null;
    final score = scenario.score(arch);
    final color = !revealed
        ? Theme.of(context).colorScheme.outline
        : switch (score) {
            2 => AppColors.emerald,
            1 => AppColors.amber,
            _ => picked == arch ? AppColors.rose : Theme.of(context).colorScheme.outline,
          };
    final isPick = picked == arch;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: isPick ? color.withValues(alpha: 0.10) : Theme.of(context).cardTheme.color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: color, width: isPick ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(arch.label, style: t.titleSmall)),
                    if (revealed)
                      Pill(
                        switch (score) { 2 => 'Best · 2 pts', 1 => 'Defensible · 1 pt', _ => '0 pts' },
                        color: score == 0 ? AppColors.rose : color,
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(arch.blurb, style: t.bodySmall),
                if (revealed) ...[
                  const SizedBox(height: 8),
                  Text(scenario.why[arch]!, style: t.bodyMedium),
                ],
                if (isPick) ...[
                  const SizedBox(height: 6),
                  Text('Your pick', style: t.labelSmall?.copyWith(color: color)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
