import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/state/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/curriculum/models.dart';
import 'data/projects.dart';

/// Projects tab: the six portfolio projects with milestone progress.
class ProjectsScreen extends ConsumerWidget {
  const ProjectsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final states = ref.watch(projectsProvider);
    int done(PortfolioProject p) =>
        p.milestones.where((m) => states[p.id]?.milestones.contains(m.id) ?? false).length;
    final finished = portfolioProjects.where((p) => done(p) == p.milestones.length).length;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            const TabHeader(
              title: 'Portfolio',
              subtitle: 'Six end-to-end projects hiring managers want to see',
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                Pill('$finished/${portfolioProjects.length} shipped', color: AppColors.emerald, icon: Icons.rocket_launch),
                const Pill('+$projectCompletionXp XP per project', color: AppColors.amber, icon: Icons.bolt),
              ]),
            ),
            const SectionLabel('Projects'),
            for (final p in portfolioProjects)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: ProjectCard(project: p, done: done(p)),
              ),
          ],
        ),
      ),
    );
  }
}

class ProjectCard extends StatelessWidget {
  const ProjectCard({super.key, required this.project, required this.done});

  final PortfolioProject project;
  final int done;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final accent = AppColors.moduleAccent(project.number);
    final total = project.milestones.length;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go(Routes.project(project.id)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: done == total
                        ? Icon(Icons.verified, color: accent, size: 20)
                        : Text('${project.number}', style: t.titleMedium?.copyWith(color: accent)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(project.title, style: t.titleMedium)),
                ],
              ),
              const SizedBox(height: 8),
              Text(project.tagline, style: t.bodyMedium?.copyWith(color: context.forge.textMuted)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Pill(project.level.label, color: accent, icon: Icons.signal_cellular_alt),
                  Pill(project.hours, color: accent, icon: Icons.schedule),
                  for (final s in project.stack.take(3)) Pill(s, color: AppColors.sky),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: done / total,
                        minHeight: 6,
                        color: done == total ? AppColors.emerald : accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text('$done/$total', style: t.labelMedium),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
