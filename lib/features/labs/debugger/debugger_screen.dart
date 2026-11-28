import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/state/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/widgets.dart';
import '../lab_catalog.dart';
import '../widgets/lab_widgets.dart';
import 'challenges.dart';
import 'live_run.dart';
import 'lint.dart';
import '../../../core/widgets/responsive.dart';

class DebuggerScreen extends ConsumerWidget {
  const DebuggerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final awarded = ref.watch(progressProvider.select((p) => p.awarded));
    final solved = debugChallenges.where((c) => awarded.contains(LabXp.debugKey(c.id))).length;
    final t = Theme.of(context).textTheme;

    Widget tile(DebugChallenge c) {
      final done = awarded.contains(LabXp.debugKey(c.id));
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            leading: Icon(
              done ? Icons.check_circle : (c.kind == ChallengeKind.prompt ? Icons.notes : Icons.data_object),
              color: done ? AppColors.emerald : Lab.debugger.color,
            ),
            title: Text(c.title, style: t.titleSmall),
            subtitle: Text(c.scenario, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.bodySmall),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => ReadableWidth(maxWidth: 960, child: DebugChallengeScreen(challenge: c))),
            ),
          ),
        ),
      );
    }

    return LabScaffold(
      title: 'Debugger',
      color: Lab.debugger.color,
      intro: 'Each challenge is a real-world broken system prompt or tool schema. Edit it until the linter '
          'reports no errors or warnings (tips are optional). Your edits are saved on the device.',
      children: [
        Wrap(spacing: 8, children: [
          Pill('$solved/${debugChallenges.length} solved', color: AppColors.emerald, icon: Icons.task_alt),
          Pill('+${LabXp.debugger} XP each', color: AppColors.amber, icon: Icons.bolt),
        ]),
        const LabSection('System prompts'),
        for (final c in debugChallenges.where((c) => c.kind == ChallengeKind.prompt)) tile(c),
        const LabSection('Tool schemas'),
        for (final c in debugChallenges.where((c) => c.kind == ChallengeKind.schema)) tile(c),
      ],
    );
  }
}

class DebugChallengeScreen extends ConsumerStatefulWidget {
  const DebugChallengeScreen({super.key, required this.challenge});

  final DebugChallenge challenge;

  @override
  ConsumerState<DebugChallengeScreen> createState() => _DebugChallengeScreenState();
}

class _DebugChallengeScreenState extends ConsumerState<DebugChallengeScreen> {
  late final TextEditingController _controller;
  LintResult? _result;
  bool _showHint = false;

  DebugChallenge get c => widget.challenge;
  String get _storeKey => 'debug.${c.id}';

  @override
  void initState() {
    super.initState();
    final saved = ref.read(labValuesProvider)[_storeKey] as String?;
    _controller = TextEditingController(text: saved ?? c.broken);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  LintResult _lint(String text) =>
      c.kind == ChallengeKind.prompt ? lintSystemPrompt(text) : lintToolSchema(text);

  void _validate() {
    FocusScope.of(context).unfocus();
    final r = _lint(_controller.text);
    ref.read(labValuesProvider.notifier).set(_storeKey, _controller.text);
    setState(() => _result = r);
    final notifier = ref.read(progressProvider.notifier);
    if (r.passes) {
      final gained = notifier.awardOnce(LabXp.debugKey(c.id), LabXp.debugger);
      showXpSnack(context, 'Challenge solved', gained);
    } else {
      notifier.registerActivity();
    }
  }

  void _setText(String text) {
    _controller.text = text;
    ref.read(labValuesProvider.notifier).set(_storeKey, text);
    setState(() => _result = null);
  }

  Future<void> _showSolution() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Show a reference solution?'),
        content: const Text('Your current edits will be replaced. Try the hint first if you haven\'t.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Show')),
        ],
      ),
    );
    if (ok == true) _setText(c.reference);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final solved = ref.watch(progressProvider.select((p) => p.awarded.contains(LabXp.debugKey(c.id))));
    final result = _result;
    return LabScaffold(
      title: c.title,
      color: Lab.debugger.color,
      intro: c.scenario,
      actions: [
        IconButton(
          tooltip: 'Reset to the broken version',
          icon: const Icon(Icons.restart_alt),
          onPressed: () => _setText(c.broken),
        ),
      ],
      children: [
        if (solved) ...[
          const SuccessBanner(title: 'Solved', body: 'You can keep refining it — XP is only awarded once.'),
          const SizedBox(height: 12),
        ],
        LabSection(c.kind == ChallengeKind.prompt ? 'System prompt' : 'Tool definition (JSON)'),
        CodeField(controller: _controller),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _validate,
                icon: const Icon(Icons.rule),
                label: const Text('Validate'),
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton(
              onPressed: () => setState(() => _showHint = !_showHint),
              child: Text(_showHint ? 'Hide hint' : 'Hint'),
            ),
          ],
        ),
        if (_showHint) ...[
          const SizedBox(height: 10),
          FeatureTile(
            icon: Icons.tips_and_updates_outlined,
            color: AppColors.amber,
            title: 'Hint',
            description: c.hint,
          ),
        ],
        if (result != null) ...[
          LabSection(
            'Diagnostics',
            trailing: Text('${result.errors} errors · ${result.warnings} warnings', style: t.labelSmall),
          ),
          DiagnosticsList(
            result: result,
            emptyText: 'Clean — no errors, warnings or tips.',
          ),
          if (result.passes)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: SuccessBanner(
                title: 'Passes the linter',
                body: 'No errors or warnings. Remaining tips are optional polish.',
              ),
            ),
        ],
        if (c.sampleInput != null) ...[
          const LabSection('Try it on a real model'),
          LiveRunCard(systemPrompt: () => _controller.text, sampleInput: c.sampleInput!),
        ],
        const SizedBox(height: 16),
        TextButton.icon(
          onPressed: _showSolution,
          icon: const Icon(Icons.visibility_outlined),
          label: const Text('Show a reference solution'),
        ),
      ],
    );
  }
}
