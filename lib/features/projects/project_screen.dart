import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/state/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/inline_code_text.dart';
import '../../core/widgets/widgets.dart';
import '../../data/curriculum/models.dart';
import '../../data/persistence/progress_repository.dart';
import '../labs/widgets/lab_widgets.dart';
import '../lesson/widgets/code_block.dart';
import '../roadmap/module_screen.dart';
import 'data/projects.dart';
import 'readme_generator.dart';
import 'widgets/arch_diagram.dart';

final _githubRepo = RegExp(r'^https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+/?$');

class ProjectScreen extends ConsumerWidget {
  const ProjectScreen({super.key, required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = projectById(projectId);
    if (p == null) return const NotFoundScreen(what: 'project');

    final t = Theme.of(context).textTheme;
    final accent = AppColors.moduleAccent(p.number);
    final state = ref.watch(projectsProvider.select((s) => s[p.id])) ?? const ProjectState();
    final done = p.milestones.where((m) => state.milestones.contains(m.id)).length;
    final readme = generateReadme(p, repoUrl: state.repoUrl, done: state.milestones);

    void toggle(String id) {
      ref.read(projectsProvider.notifier).toggleMilestone(p.id, id);
      final s = ref.read(projectsProvider)[p.id]!;
      final notifier = ref.read(progressProvider.notifier);
      if (p.milestones.every((m) => s.milestones.contains(m.id))) {
        showXpSnack(context, 'Project shipped', notifier.awardOnce(projectXpKey(p.id), projectCompletionXp));
      } else {
        notifier.registerActivity();
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text('Project ${p.number}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          Text(p.title, style: t.headlineSmall),
          const SizedBox(height: 8),
          Text(p.tagline, style: t.bodyMedium?.copyWith(color: context.forge.textMuted)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            Pill(p.level.label, color: accent, icon: Icons.signal_cellular_alt),
            Pill(p.hours, color: accent, icon: Icons.schedule),
            Pill('$done/${p.milestones.length} milestones', color: AppColors.emerald, icon: Icons.task_alt),
          ]),
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final s in p.stack) Chip(label: Text(s), visualDensity: VisualDensity.compact),
          ]),
          const SizedBox(height: 16),
          _Callout(icon: Icons.trending_up, color: AppColors.amber, title: 'Business ROI', body: p.roi),
          const LabSection('What you will build'),
          Text(p.problem, style: t.bodyMedium),
          const LabSection('System architecture'),
          ArchDiagram(layers: p.architecture),
          LabSection('Implementation checklist', trailing: Text('$done/${p.milestones.length}', style: t.labelMedium)),
          Card(
            child: Column(
              children: [
                for (final (i, m) in p.milestones.indexed)
                  CheckboxListTile(
                    value: state.milestones.contains(m.id),
                    onChanged: (_) => toggle(m.id),
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text('${i + 1}. ${m.title}', style: t.titleSmall),
                    subtitle: Text(m.detail, style: t.bodySmall),
                  ),
              ],
            ),
          ),
          const LabSection('GitHub repository'),
          _RepoField(projectId: p.id, initial: state.repoUrl),
          const LabSection('Starter folder structure'),
          CodeBlock(sample: CodeSample(title: 'Suggested layout', language: 'plaintext', code: p.folderTree)),
          const LabSection('Key code snippets'),
          for (final (i, s) in p.snippets.indexed) ...[
            if (i > 0) const SizedBox(height: 20),
            CodeBlock(sample: s),
          ],
          const LabSection('README.md generator'),
          Text(
            'A professional README built from this project: ROI, features, Mermaid architecture diagram, setup, '
            'configuration, eval targets and a roadmap that reflects your checked milestones.',
            style: t.bodySmall,
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: () => copyToClipboard(context, readme, what: 'README.md'),
            icon: const Icon(Icons.copy_all),
            label: const Text('Copy README.md'),
          ),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              shape: const Border(),
              title: Text('Preview README', style: t.titleSmall),
              childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              children: [
                CodeBlock(sample: CodeSample(title: 'README.md', language: 'markdown', code: readme)),
              ],
            ),
          ),
          LabSection(
            'Resume bullets (ATS-friendly)',
            trailing: TextButton(
              onPressed: () => copyToClipboard(
                context,
                p.resumeBullets.map((b) => '• $b').join('\n'),
                what: 'Resume bullets',
              ),
              child: const Text('Copy all'),
            ),
          ),
          for (final b in p.resumeBullets)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 3),
                        child: Icon(Icons.workspace_premium_outlined, size: 18, color: AppColors.emerald),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(b, style: t.bodyMedium)),
                      IconButton(
                        tooltip: 'Copy bullet',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.copy_rounded, size: 18),
                        onPressed: () => copyToClipboard(context, b, what: 'Bullet'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const LabSection('2-minute demo video checklist'),
          Card(
            child: Column(
              children: [
                for (final (i, d) in p.demoChecklist.indexed)
                  CheckboxListTile(
                    value: state.milestones.contains('demo-$i'),
                    onChanged: (_) => ref.read(projectsProvider.notifier).toggleMilestone(p.id, 'demo-$i'),
                    controlAffinity: ListTileControlAffinity.leading,
                    dense: true,
                    title: InlineCodeText(d, style: t.bodyMedium),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Callout extends StatelessWidget {
  const _Callout({required this.icon, required this.color, required this.title, required this.body});

  final IconData icon;
  final Color color;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(width: 8),
            Text(title, style: t.titleSmall?.copyWith(color: color)),
          ]),
          const SizedBox(height: 6),
          Text(body, style: t.bodyMedium),
        ],
      ),
    );
  }
}

class _RepoField extends ConsumerStatefulWidget {
  const _RepoField({required this.projectId, required this.initial});

  final String projectId;
  final String initial;

  @override
  ConsumerState<_RepoField> createState() => _RepoFieldState();
}

class _RepoFieldState extends ConsumerState<_RepoField> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _valid => _githubRepo.hasMatch(_controller.text.trim());

  void _save() {
    final text = _controller.text.trim();
    if (text.isEmpty || _valid) {
      ref.read(projectsProvider.notifier).setRepoUrl(widget.projectId, text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = _controller.text.trim();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: InputDecoration(
              hintText: 'https://github.com/you/project',
              errorText: text.isEmpty || _valid ? null : 'Use https://github.com/owner/repo',
              helperText: 'Saved on this device and used in the README clone command',
            ),
            onChanged: (_) {
              setState(() {});
              _save();
            },
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filledTonal(
          tooltip: 'Open on GitHub',
          onPressed: _valid
              ? () => launchUrl(Uri.parse(text), mode: LaunchMode.externalApplication)
              : null,
          icon: const Icon(Icons.open_in_new),
        ),
      ],
    );
  }
}
