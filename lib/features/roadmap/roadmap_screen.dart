import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/state/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/responsive.dart';
import '../../core/widgets/widgets.dart';
import '../../data/curriculum/curriculum.dart';
import '../../data/curriculum/models.dart';
import '../../data/models/day.dart';
import '../../data/models/user_progress.dart';
import 'widgets/module_visuals.dart';
import 'widgets/skill_radar.dart';

/// Width from which the dashboard puts the skill radar beside the summary.
const _wideDashboard = 860.0;

/// Roadmap tab: home dashboard + the 8-module Zero-to-Hero path.
class RoadmapScreen extends ConsumerWidget {
  const RoadmapScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final progress = ref.watch(progressProvider);
    final role = ref.watch(settingsProvider.select((s) => s.role));
    final today = ref.watch(todayProvider)();

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: TabHeader(
                title: 'Zero → Hero',
                subtitle: role == null
                    ? 'AI Automation & Agents Engineer · 2026 stack'
                    : 'Track: ${role.label}',
              ),
            ),
            SliverLayoutBuilder(builder: (context, c) {
              final summary = [
                _StatsRow(progress: progress, today: today),
                const SizedBox(height: 12),
                _LevelCard(progress: progress, today: today),
                const SizedBox(height: 12),
                const _ContinueCard(),
              ];
              if (c.crossAxisExtent >= _wideDashboard) {
                // Desktop / tablet landscape: summary on the left, radar on the right.
                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  sliver: SliverToBoxAdapter(
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(flex: 3, child: Column(children: summary)),
                      const SizedBox(width: 16),
                      const Expanded(flex: 2, child: _RadarCard()),
                    ]),
                  ),
                );
              }
              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                sliver: SliverList.list(children: [
                  ...summary,
                  const SizedBox(height: 12),
                  const _RadarCard(),
                ]),
              );
            }),
            const SliverToBoxAdapter(child: SectionLabel('The path · 8 modules')),
            SliverLayoutBuilder(builder: (context, c) {
              if (AdaptiveGrid.columnsFor(c.crossAxisExtent - 40, minTileWidth: 380) > 1) {
                return SliverPadding(
                  padding: const EdgeInsets.only(bottom: 12),
                  sliver: SliverToBoxAdapter(
                    child: AdaptiveGrid(minTileWidth: 380, maxColumns: 2, children: [
                      for (final m in Curriculum.modules) ModuleCard(module: m, completed: progress.completedIn(m)),
                    ]),
                  ),
                );
              }
              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                sliver: SliverList.separated(
                  itemCount: Curriculum.modules.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final m = Curriculum.modules[i];
                    return ModuleCard(module: m, completed: progress.completedIn(m));
                  },
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.progress, required this.today});

  final UserProgress progress;
  final int today;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _Stat(
          icon: Icons.bolt,
          color: AppColors.amber,
          value: '${progress.xp}',
          label: 'total XP',
        ),
        const SizedBox(width: 10),
        _Stat(
          icon: Icons.local_fire_department,
          color: AppColors.rose,
          value: '${progress.liveStreak(today)}',
          label: 'day streak',
        ),
        const SizedBox(width: 10),
        _Stat(
          icon: Icons.task_alt,
          color: AppColors.emerald,
          value: '${progress.completed.length}/${Curriculum.allLessons.length}',
          label: 'lessons',
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Expanded(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: color, size: 20),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: t.titleLarge),
              ),
              Text(label, style: t.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}

/// Level progress plus the last 7 days of activity.
class _LevelCard extends StatelessWidget {
  const _LevelCard({required this.progress, required this.today});

  final UserProgress progress;
  final int today;

  static const _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final level = progress.level;
    final toNext = UserProgress.xpForLevel(level + 1) - progress.xp;
    final active = progress.activeDays.toSet();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Level $level', style: t.titleMedium),
                const Spacer(),
                Flexible(
                  child: Text(
                    '$toNext XP to level ${level + 1}',
                    style: t.bodySmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress.levelProgress,
                minHeight: 8,
                color: AppColors.amber,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var d = today - 6; d <= today; d++)
                  _DayDot(
                    label: _weekdays[Day.toDate(d).weekday - 1],
                    active: active.contains(d),
                    isToday: d == today,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DayDot extends StatelessWidget {
  const _DayDot({required this.label, required this.active, required this.isToday});

  final String label;
  final bool active;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final forge = context.forge;
    return Semantics(
      label: '$label ${active ? 'active' : 'inactive'}${isToday ? ', today' : ''}',
      excludeSemantics: true,
      child: Column(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active ? AppColors.emerald.withValues(alpha: 0.18) : forge.surfaceHigh,
              border: Border.all(
                color: isToday ? AppColors.indigo : Colors.transparent,
                width: 2,
              ),
            ),
            child: active
                ? const Icon(Icons.check, size: 16, color: AppColors.emerald)
                : null,
          ),
          const SizedBox(height: 4),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}

/// "Continue learning" — the next lesson to open, or a finish banner.
class _ContinueCard extends ConsumerWidget {
  const _ContinueCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final lesson = ref.watch(continueLessonProvider);
    final progress = ref.watch(progressProvider);

    if (lesson == null) {
      return const FeatureTile(
        icon: Icons.emoji_events_outlined,
        color: AppColors.emerald,
        title: 'Curriculum complete',
        description:
            'All 30 lessons done. Keep your edge with the Labs, ship the portfolio projects and drill interview flashcards.',
      );
    }

    final module = Curriculum.moduleOfLesson(lesson.id)!;
    final accent = AppColors.moduleAccent(module.number);
    final index = module.lessons.indexOf(lesson) + 1;
    final started = progress.completed.isNotEmpty || progress.lastLessonId != null;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(Routes.lesson(lesson.id)),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [accent.withValues(alpha: 0.20), Colors.transparent],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                started ? 'CONTINUE LEARNING' : 'START HERE',
                style: t.labelSmall?.copyWith(color: accent, letterSpacing: 1.2),
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ModuleBadge(number: module.number, color: accent, size: 44),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(lesson.title, style: t.titleMedium),
                        const SizedBox(height: 4),
                        Text(
                          'Module ${module.number} · Lesson $index of ${module.lessons.length}',
                          style: t.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Pill('${lesson.minutes} min', color: accent, icon: Icons.schedule),
                  Pill('+${lesson.xp} XP', color: AppColors.amber, icon: Icons.bolt),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => context.push(Routes.lesson(lesson.id)),
                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                  label: Text(started ? 'Resume' : 'Start'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RadarCard extends ConsumerWidget {
  const _RadarCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final values = ref.watch(skillRadarProvider);
    final axes = SkillAxis.values;
    final anyProgress = values.any((v) => v > 0);

    var strongest = 0;
    var weakest = 0;
    for (var i = 1; i < values.length; i++) {
      if (values[i] > values[strongest]) strongest = i;
      if (values[i] < values[weakest]) weakest = i;
    }
    final overall = values.fold(0.0, (s, v) => s + v) / values.length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Skill radar', style: t.titleMedium)),
                Text('${overall.round()}% overall', style: t.labelMedium),
              ],
            ),
            const SizedBox(height: 8),
            SkillRadar(values: values),
            const SizedBox(height: 8),
            Text(
              anyProgress
                  ? 'Strongest: ${axes[strongest].label} · Focus next: ${axes[weakest].label}'
                  : 'Each axis grows as you finish lessons (70%) and ace their knowledge checks (30%).',
              style: t.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// Tappable module card used in the path list.
class ModuleCard extends StatelessWidget {
  const ModuleCard({super.key, required this.module, required this.completed});

  final CurriculumModule module;
  final int completed;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final accent = AppColors.moduleAccent(module.number);
    final count = module.lessons.length;
    final done = completed == count;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go(Routes.module(module.id)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ModuleBadge(number: module.number, color: accent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'MODULE ${module.number}',
                          style: t.labelSmall?.copyWith(color: accent, letterSpacing: 1),
                        ),
                        Text(module.title, style: t.titleMedium),
                      ],
                    ),
                  ),
                  if (done) const Icon(Icons.verified, color: AppColors.emerald),
                ],
              ),
              const SizedBox(height: 10),
              Text(module.tagline, style: t.bodyMedium?.copyWith(color: context.forge.textMuted)),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  Pill('$completed/$count lessons', color: accent, icon: Icons.menu_book_outlined),
                  Pill('${module.totalMinutes} min', color: accent, icon: Icons.schedule),
                  Pill(module.level.label, color: accent, icon: Icons.signal_cellular_alt),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: count == 0 ? 0 : completed / count,
                  minHeight: 6,
                  color: done ? AppColors.emerald : accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
