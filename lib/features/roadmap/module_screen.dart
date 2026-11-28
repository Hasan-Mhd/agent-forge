import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/state/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/curriculum/curriculum.dart';
import '../../data/curriculum/models.dart';
import 'widgets/module_visuals.dart';

/// Module detail: summary, outcomes and the lesson list with progress.
class ModuleScreen extends ConsumerWidget {
  const ModuleScreen({super.key, required this.moduleId});

  final String moduleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final module = Curriculum.moduleById(moduleId);
    if (module == null) return const NotFoundScreen(what: 'module');

    final t = Theme.of(context).textTheme;
    final accent = AppColors.moduleAccent(module.number);
    final progress = ref.watch(progressProvider);
    final done = progress.completedIn(module);
    final score = progress.skillScore(module);

    return Scaffold(
      appBar: AppBar(title: Text('Module ${module.number}')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ModuleBadge(number: module.number, color: accent, size: 52),
              const SizedBox(width: 14),
              Expanded(child: Text(module.title, style: t.headlineSmall)),
            ],
          ),
          const SizedBox(height: 14),
          Text(module.summary, style: t.bodyMedium?.copyWith(color: context.forge.textMuted)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Pill('$done/${module.lessons.length} done', color: accent, icon: Icons.task_alt),
              Pill('${module.totalMinutes} min', color: accent, icon: Icons.schedule),
              Pill('${module.totalXp} XP', color: AppColors.amber, icon: Icons.bolt),
              Pill('Skill ${score.round()}%', color: AppColors.emerald, icon: Icons.radar),
            ],
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('What you will be able to do', style: t.titleSmall),
                  const SizedBox(height: 10),
                  for (final o in module.outcomes)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.arrow_right_alt, size: 20, color: accent),
                          const SizedBox(width: 8),
                          Expanded(child: Text(o, style: t.bodyMedium)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text('LESSONS', style: t.labelSmall?.copyWith(letterSpacing: 1.2)),
          const SizedBox(height: 10),
          for (final (i, lesson) in module.lessons.indexed) ...[
            LessonTile(
              lesson: lesson,
              index: i + 1,
              accent: accent,
              completed: progress.isCompleted(lesson.id),
              quizBest: progress.quizBest[lesson.id],
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class LessonTile extends ConsumerWidget {
  const LessonTile({
    super.key,
    required this.lesson,
    required this.index,
    required this.accent,
    required this.completed,
    this.quizBest,
  });

  final Lesson lesson;
  final int index;
  final Color accent;
  final bool completed;
  final int? quizBest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final bookmarked = ref.watch(bookmarksProvider.select((b) => b.contains('lesson:${lesson.id}')));
    final hasNote = ref.watch(notesProvider.select((n) => n.containsKey(lesson.id)));
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(Routes.lesson(lesson.id)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: completed ? AppColors.emerald : accent.withValues(alpha: 0.15),
                ),
                child: completed
                    ? const Icon(Icons.check, size: 18, color: Colors.white)
                    : Text('$index', style: t.labelLarge?.copyWith(color: accent)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(lesson.title, style: t.titleSmall),
                    const SizedBox(height: 4),
                    Text(lesson.summary, style: t.bodySmall),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _Meta(icon: Icons.schedule, text: '${lesson.minutes} min'),
                        _Meta(icon: Icons.bolt, text: '${lesson.xp} XP'),
                        _Meta(
                          icon: Icons.quiz_outlined,
                          text: quizBest == null ? 'Quiz —' : 'Quiz $quizBest/3',
                          color: quizBest == 3 ? AppColors.emerald : null,
                        ),
                        if (bookmarked)
                          const Icon(Icons.bookmark, size: 15, color: AppColors.amber),
                        if (hasNote)
                          const Icon(Icons.sticky_note_2_outlined, size: 15, color: AppColors.sky),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Meta extends StatelessWidget {
  const _Meta({required this.icon, required this.text, this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.forge.textMuted;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: c),
        const SizedBox(width: 4),
        Text(text, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: c)),
      ],
    );
  }
}

/// Shown when a deep link names an unknown module or lesson.
class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key, required this.what});

  final String what;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.search_off, size: 48),
                const SizedBox(height: 12),
                Text('That $what does not exist.', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => context.go(Routes.roadmap),
                  child: const Text('Back to the roadmap'),
                ),
              ],
            ),
          ),
        ),
      );
}
