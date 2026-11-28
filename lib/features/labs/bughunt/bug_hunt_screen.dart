import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/state/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../lab_catalog.dart';
import '../widgets/lab_widgets.dart';
import 'traces.dart';
import '../../../core/widgets/responsive.dart';

/// Saved answers for one trace: original option indexes (not display order).
({int? root, int? fix}) _answers(Map<String, Object?> values, String id) {
  final raw = values['bug.$id'];
  if (raw is! Map) return (root: null, fix: null);
  return (root: (raw['r'] as num?)?.toInt(), fix: (raw['f'] as num?)?.toInt());
}

class BugHuntScreen extends ConsumerWidget {
  const BugHuntScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final values = ref.watch(labValuesProvider);
    final awarded = ref.watch(progressProvider.select((p) => p.awarded));
    final solved = bugTraces.where((b) => awarded.contains(LabXp.bugKey(b.id))).length;
    final t = Theme.of(context).textTheme;

    return LabScaffold(
      title: 'Bug Hunt',
      color: Lab.bugHunt.color,
      intro: 'Each case is a simulated agent execution trace from a production incident. Read the trace, '
          'pick the root cause, then the fix. Get both right to clear the case.',
      children: [
        Wrap(spacing: 8, children: [
          Pill('$solved/${bugTraces.length} cleared', color: AppColors.emerald, icon: Icons.task_alt),
          Pill('+${LabXp.bugHunt} XP each', color: AppColors.amber, icon: Icons.bolt),
        ]),
        const SizedBox(height: 12),
        for (final (i, b) in bugTraces.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Builder(builder: (context) {
              final a = _answers(values, b.id);
              final answered = a.root != null && a.fix != null;
              final cleared = awarded.contains(LabXp.bugKey(b.id));
              return Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: CircleAvatar(
                    backgroundColor: (cleared ? AppColors.emerald : Lab.bugHunt.color).withValues(alpha: 0.15),
                    child: cleared
                        ? const Icon(Icons.check, color: AppColors.emerald)
                        : Text('${i + 1}', style: t.labelLarge?.copyWith(color: Lab.bugHunt.color)),
                  ),
                  title: Text(b.title, style: t.titleSmall),
                  subtitle: Text(
                    answered ? b.failureMode : b.setup,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.bodySmall,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => ReadableWidth(maxWidth: 960, child: BugTraceScreen(trace: b))),
                  ),
                ),
              );
            }),
          ),
      ],
    );
  }
}

class BugTraceScreen extends ConsumerWidget {
  const BugTraceScreen({super.key, required this.trace});

  final BugTrace trace;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final a = _answers(ref.watch(labValuesProvider), trace.id);
    final done = a.root != null && a.fix != null;
    final allRight = done && a.root == trace.rootCause.answer && a.fix == trace.fix.answer;

    void save({int? root, int? fix}) {
      final next = {'r': root ?? a.root, 'f': fix ?? a.fix};
      ref.read(labValuesProvider.notifier).set('bug.${trace.id}', next);
      final finished = next['r'] != null && next['f'] != null;
      final notifier = ref.read(progressProvider.notifier);
      if (finished && next['r'] == trace.rootCause.answer && next['f'] == trace.fix.answer) {
        showXpSnack(context, 'Case cleared', notifier.awardOnce(LabXp.bugKey(trace.id), LabXp.bugHunt));
      } else {
        notifier.registerActivity();
      }
    }

    return LabScaffold(
      title: trace.title,
      color: Lab.bugHunt.color,
      intro: trace.setup,
      actions: [
        if (a.root != null)
          IconButton(
            tooltip: 'Try this case again',
            icon: const Icon(Icons.restart_alt),
            onPressed: () => ref.read(labValuesProvider.notifier).set('bug.${trace.id}', null),
          ),
      ],
      children: [
        const LabSection('Execution trace'),
        _Timeline(steps: trace.steps),
        const LabSection('1 · What is the root cause?'),
        _ChoiceBlock(
          seed: '${trace.id}-root',
          choice: trace.rootCause,
          picked: a.root,
          onPick: (i) => save(root: i),
        ),
        if (a.root != null) ...[
          const LabSection('2 · What is the right fix?'),
          _ChoiceBlock(
            seed: '${trace.id}-fix',
            choice: trace.fix,
            picked: a.fix,
            onPick: (i) => save(fix: i),
          ),
        ],
        if (done) ...[
          const SizedBox(height: 8),
          if (allRight)
            SuccessBanner(title: 'Case cleared: ${trace.failureMode}', body: 'Both the diagnosis and the fix are right.')
          else
            FeatureTile(
              icon: Icons.school_outlined,
              color: AppColors.amber,
              title: 'Failure mode: ${trace.failureMode}',
              description: 'Read the explanations above, then tap the reset icon to try again.',
            ),
        ],
        const SizedBox(height: 4),
        Text('Answers are saved on this device.', style: t.bodySmall),
      ],
    );
  }
}

class _Timeline extends StatelessWidget {
  const _Timeline({required this.steps});

  final List<TraceStep> steps;

  static (IconData, Color, String) _style(StepKind k) => switch (k) {
        StepKind.system => (Icons.settings_outlined, const Color(0xFF94A3B8), 'SYSTEM'),
        StepKind.user => (Icons.person_outline, AppColors.sky, 'USER'),
        StepKind.thought => (Icons.psychology_outlined, const Color(0xFF8B5CF6), 'THOUGHT'),
        StepKind.toolCall => (Icons.call_made, AppColors.indigoLight, 'TOOL CALL'),
        StepKind.toolResult => (Icons.call_received, AppColors.emerald, 'TOOL RESULT'),
        StepKind.assistant => (Icons.smart_toy_outlined, AppColors.amber, 'ASSISTANT'),
        StepKind.error => (Icons.error_outline, AppColors.rose, 'ERROR'),
      };

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.forge.codeBackground,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          for (final (i, s) in steps.indexed)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Builder(builder: (context) {
                    final (icon, color, _) = _style(s.kind);
                    return Column(
                      children: [
                        Icon(icon, size: 16, color: color),
                        if (i < steps.length - 1)
                          Expanded(child: Container(width: 1.5, color: const Color(0xFF263049))),
                      ],
                    );
                  }),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Builder(builder: (context) {
                            final (_, color, label) = _style(s.kind);
                            return Text(
                              s.meta == null ? label : '$label · ${s.meta}',
                              style: t.labelSmall?.copyWith(color: color, letterSpacing: 0.8),
                            );
                          }),
                          const SizedBox(height: 3),
                          Text(
                            s.content,
                            style: AppTypography.mono(size: 12, height: 1.4, color: const Color(0xFFDCE2F0)),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ChoiceBlock extends StatelessWidget {
  const _ChoiceBlock({required this.seed, required this.choice, required this.picked, required this.onPick});

  final String seed;
  final Choice choice;

  /// Original index of the picked option.
  final int? picked;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final outline = Theme.of(context).colorScheme.outline;
    final order = shuffledOrder(seed, choice.options.length);
    final revealed = picked != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final i in order)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Builder(builder: (context) {
              final isAnswer = i == choice.answer;
              final isPick = i == picked;
              final color = !revealed
                  ? outline
                  : isAnswer
                      ? AppColors.emerald
                      : (isPick ? AppColors.rose : outline);
              return Material(
                color: revealed && (isAnswer || isPick) ? color.withValues(alpha: 0.10) : Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: color),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: revealed ? null : () => onPick(i),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          !revealed
                              ? Icons.radio_button_off
                              : isAnswer
                                  ? Icons.check_circle
                                  : (isPick ? Icons.cancel : Icons.radio_button_off),
                          size: 20,
                          color: revealed ? color : context.forge.textMuted,
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: Text(choice.options[i], style: t.bodyMedium)),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        if (revealed)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: context.forge.surfaceHigh,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text.rich(TextSpan(children: [
              TextSpan(
                text: picked == choice.answer ? 'Correct. ' : 'Not quite. ',
                style: t.labelLarge?.copyWith(
                  color: picked == choice.answer ? AppColors.emerald : AppColors.rose,
                ),
              ),
              TextSpan(text: choice.explanation, style: t.bodyMedium),
            ])),
          ),
      ],
    );
  }
}
