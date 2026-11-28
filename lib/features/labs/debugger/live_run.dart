import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ai/byok.dart';
import '../../../core/ai/llm_client.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';

/// Splits the edited system prompt and the sample into (system, user). A
/// `{ticket_text}` slot in the prompt is filled with the input instead.
(String, String) liveMessages(String systemPrompt, String input) {
  const slot = '{ticket_text}';
  if (systemPrompt.contains(slot)) {
    return (systemPrompt.replaceAll(slot, input), 'Handle the ticket above.');
  }
  return (systemPrompt, input);
}

/// Runs the learner's prompt against their own model (BYOK). Hidden behind a
/// clear "needs your key" state when no key is saved.
class LiveRunCard extends ConsumerStatefulWidget {
  const LiveRunCard({super.key, required this.systemPrompt, required this.sampleInput});

  /// Reads the current editor text at run time.
  final String Function() systemPrompt;
  final String sampleInput;

  @override
  ConsumerState<LiveRunCard> createState() => _LiveRunCardState();
}

class _LiveRunCardState extends ConsumerState<LiveRunCard> {
  late final _input = TextEditingController(text: widget.sampleInput);
  bool _running = false;
  String? _output;
  String? _error;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _run() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _running = true;
      _output = null;
      _error = null;
    });
    final (system, user) = liveMessages(widget.systemPrompt(), _input.text);
    try {
      final reply = await ref.read(byokProvider.notifier).run(system: system, user: user);
      if (mounted) setState(() => _output = reply);
    } on LlmException catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final byok = ref.watch(byokProvider).value;
    final hasKey = byok?.hasKey ?? false;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              const Icon(Icons.bolt, color: AppColors.amber, size: 20),
              const SizedBox(width: 8),
              Expanded(child: Text('Run it live (optional)', style: t.titleSmall)),
            ]),
            const SizedBox(height: 6),
            if (!hasKey) ...[
              Text(
                'See how a real model behaves with your prompt — including whether the injection attempt works. '
                'Requires your own API key.',
                style: t.bodySmall,
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => context.push(Routes.settings),
                icon: const Icon(Icons.key_outlined),
                label: const Text('Add an API key in Settings'),
              ),
            ] else ...[
              Text('Uses ${byok!.provider.label} · ${byok.effectiveModel}. Usage is billed to your key.',
                  style: t.bodySmall),
              const SizedBox(height: 10),
              TextField(
                controller: _input,
                minLines: 2,
                maxLines: 6,
                decoration: const InputDecoration(labelText: 'Test input'),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _running ? null : _run,
                icon: _running
                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.play_arrow_rounded),
                label: Text(_running ? 'Running…' : 'Run with my model'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(_error!, style: t.bodySmall?.copyWith(color: AppColors.rose)),
              ],
              if (_output != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: context.forge.codeBackground,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: SelectableText(
                    _output!,
                    style: AppTypography.mono(size: 12.5, height: 1.45, color: const Color(0xFFDCE2F0)),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
