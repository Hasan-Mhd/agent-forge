import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/ai/byok.dart';
import '../../core/ai/llm_client.dart';
import '../../core/state/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../data/persistence/settings_repository.dart';
import '../labs/widgets/lab_widgets.dart';

const appVersion = '1.0.0';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset all progress?'),
        content: const Text(
          'This permanently deletes lesson progress, XP, streaks, quiz scores, notes, bookmarks, lab work, '
          'project checklists, flashcard schedules and STAR stories on this device. It cannot be undone. '
          'Your theme, profile and API key are kept.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.rose),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete everything'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(progressProvider.notifier).reset();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Progress reset')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final s = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          const LabSection('Appearance'),
          SegmentedButton<ThemeMode>(
            segments: const [
              ButtonSegment(value: ThemeMode.dark, label: Text('Dark'), icon: Icon(Icons.dark_mode_outlined)),
              ButtonSegment(value: ThemeMode.light, label: Text('Light'), icon: Icon(Icons.light_mode_outlined)),
              ButtonSegment(value: ThemeMode.system, label: Text('System'), icon: Icon(Icons.brightness_auto)),
            ],
            selected: {s.themeMode},
            onSelectionChanged: (v) => n.setThemeMode(v.first),
          ),
          const LabSection('Learning profile'),
          DropdownButtonFormField<LearnerLevel>(
            initialValue: s.level,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Current level'),
            items: [
              for (final l in LearnerLevel.values) DropdownMenuItem(value: l, child: Text(l.label)),
            ],
            onChanged: (l) => n.setProfile(level: l),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<TargetRole>(
            initialValue: s.role,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Target role'),
            items: [
              for (final r in TargetRole.values) DropdownMenuItem(value: r, child: Text(r.label)),
            ],
            onChanged: (r) => n.setProfile(role: r),
          ),
          const LabSection('Your own AI key (optional)'),
          Text(
            'Everything in AgentForge works offline. Add your own API key only if you want to run prompts '
            'live (for example in the Prompt Debugger). The key is stored in Android\'s encrypted storage, '
            'sent only to the provider you choose, and you pay that provider for usage.',
            style: t.bodySmall,
          ),
          const SizedBox(height: 12),
          const _ByokSection(),
          const LabSection('Data'),
          Card(
            child: ListTile(
              leading: const Icon(Icons.delete_forever_outlined, color: AppColors.rose),
              title: const Text('Reset all progress'),
              subtitle: const Text('Lessons, XP, notes, labs, projects, flashcards, stories'),
              onTap: () => _confirmReset(context, ref),
            ),
          ),
          const LabSection('About'),
          Text('AgentForge $appVersion', style: t.titleSmall),
          const SizedBox(height: 4),
          Text(
            'Offline-first course for AI Automation & Agents Engineers. Course content, labs and progress live '
            'on this device; nothing is collected. Model names and prices reflect November 2026 and change often.',
            style: t.bodySmall?.copyWith(color: context.forge.textMuted),
          ),
        ],
      ),
    );
  }
}

class _ByokSection extends ConsumerStatefulWidget {
  const _ByokSection();

  @override
  ConsumerState<_ByokSection> createState() => _ByokSectionState();
}

class _ByokSectionState extends ConsumerState<_ByokSection> {
  final _key = TextEditingController();
  final _model = TextEditingController();
  bool _obscure = true;
  bool _testing = false;
  String? _result;
  bool _resultOk = false;
  LlmProvider? _modelFor;

  @override
  void dispose() {
    _key.dispose();
    _model.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    setState(() {
      _testing = true;
      _result = null;
    });
    try {
      final reply = await ref.read(byokProvider.notifier).run(
            system: 'You are a connectivity check. Reply with exactly: OK',
            user: 'ping',
            maxTokens: 16,
          );
      setState(() {
        _resultOk = true;
        _result = 'Connected. The model replied: "${reply.length > 60 ? '${reply.substring(0, 60)}…' : reply}"';
      });
    } on LlmException catch (e) {
      setState(() {
        _resultOk = false;
        _result = e.toString();
      });
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final async = ref.watch(byokProvider);
    final state = async.value;
    if (state == null) return const LinearProgressIndicator();
    if (_modelFor != state.provider) {
      _model.text = state.model;
      _modelFor = state.provider;
    }
    final n = ref.read(byokProvider.notifier);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<LlmProvider>(
              initialValue: state.provider,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Provider'),
              items: [for (final p in LlmProvider.values) DropdownMenuItem(value: p, child: Text(p.label))],
              onChanged: (p) {
                if (p == null) return;
                setState(() => _result = null);
                n.setProvider(p);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _model,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: 'Model id',
                hintText: state.provider.defaultModel,
                helperText: 'Leave empty for ${state.provider.defaultModel}',
              ),
              onChanged: n.setModel,
            ),
            const SizedBox(height: 12),
            if (state.hasKey)
              Row(
                children: [
                  const Icon(Icons.lock_outline, color: AppColors.emerald, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text('${state.provider.label} key saved securely', style: t.bodyMedium)),
                  TextButton(
                    onPressed: () {
                      n.removeKey();
                      setState(() => _result = null);
                    },
                    child: const Text('Remove'),
                  ),
                ],
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _key,
                      obscureText: _obscure,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration: InputDecoration(
                        labelText: 'API key',
                        hintText: state.provider.keyHint,
                        suffixIcon: IconButton(
                          tooltip: _obscure ? 'Show key' : 'Hide key',
                          icon: Icon(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: FilledButton(
                      onPressed: _key.text.trim().length < 8
                          ? null
                          : () async {
                              await n.saveKey(_key.text);
                              _key.clear();
                            },
                      child: const Text('Save'),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: state.hasKey && !_testing ? _test : null,
              icon: _testing
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.wifi_tethering),
              label: Text(_testing ? 'Testing…' : 'Test connection'),
            ),
            if (_result != null) ...[
              const SizedBox(height: 10),
              Text(_result!, style: t.bodySmall?.copyWith(color: _resultOk ? AppColors.emerald : AppColors.rose)),
            ],
          ],
        ),
      ),
    );
  }
}
