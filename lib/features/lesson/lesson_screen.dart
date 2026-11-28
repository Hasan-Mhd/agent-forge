import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/state/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/inline_code_text.dart';
import '../../core/widgets/widgets.dart';
import '../../data/curriculum/curriculum.dart';
import '../../data/curriculum/models.dart';
import '../roadmap/module_screen.dart';
import 'widgets/code_block.dart';
import 'widgets/flow_card.dart';
import 'widgets/knowledge_check.dart';
import 'widgets/lesson_markdown.dart';
import 'widgets/lesson_notes.dart';

/// Full-screen lesson reader: concept → flow → code → pitfalls → takeaways →
/// knowledge check → notes → complete / next.
class LessonScreen extends ConsumerStatefulWidget {
  const LessonScreen({super.key, required this.lessonId});

  final String lessonId;

  @override
  ConsumerState<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends ConsumerState<LessonScreen> {
  final _scroll = ScrollController();
  final _readProgress = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    if (Curriculum.lessonById(widget.lessonId) != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(progressProvider.notifier).openLesson(widget.lessonId);
      });
    }
  }

  void _onScroll() {
    final p = _scroll.position;
    _readProgress.value = p.maxScrollExtent <= 0 ? 1 : (p.pixels / p.maxScrollExtent).clamp(0, 1);
  }

  @override
  void dispose() {
    _scroll.dispose();
    _readProgress.dispose();
    super.dispose();
  }

  void _complete(Lesson lesson) {
    final before = ref.read(progressProvider).xp;
    ref.read(progressProvider.notifier).completeLesson(lesson);
    final gained = ref.read(progressProvider).xp - before;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(gained > 0 ? 'Lesson complete · +$gained XP' : 'Lesson complete'),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final lesson = Curriculum.lessonById(widget.lessonId);
    if (lesson == null) return const NotFoundScreen(what: 'lesson');

    final module = Curriculum.moduleOfLesson(lesson.id)!;
    final accent = AppColors.moduleAccent(module.number);
    final index = module.lessons.indexOf(lesson) + 1;
    final t = Theme.of(context).textTheme;
    final completed = ref.watch(progressProvider.select((p) => p.isCompleted(lesson.id)));
    final bookmarkId = 'lesson:${lesson.id}';
    final bookmarked = ref.watch(bookmarksProvider.select((b) => b.contains(bookmarkId)));
    final next = Curriculum.nextLesson(lesson.id);

    return Scaffold(
      appBar: AppBar(
        title: Text('Module ${module.number} · $index/${module.lessons.length}'),
        actions: [
          IconButton(
            tooltip: bookmarked ? 'Remove bookmark' : 'Bookmark lesson',
            onPressed: () => ref.read(bookmarksProvider.notifier).toggle(bookmarkId),
            icon: Icon(
              bookmarked ? Icons.bookmark : Icons.bookmark_border,
              color: bookmarked ? AppColors.amber : null,
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: ValueListenableBuilder<double>(
            valueListenable: _readProgress,
            builder: (_, v, _) => LinearProgressIndicator(
              value: v,
              minHeight: 3,
              color: accent,
              backgroundColor: Colors.transparent,
            ),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
          children: [
            Text(module.title.toUpperCase(),
                style: t.labelSmall?.copyWith(color: accent, letterSpacing: 1.1)),
            const SizedBox(height: 6),
            Text(lesson.title, style: t.headlineMedium),
            const SizedBox(height: 8),
            Text(lesson.summary, style: t.bodyMedium?.copyWith(color: context.forge.textMuted)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                Pill('${lesson.minutes} min read', color: accent, icon: Icons.schedule),
                Pill('+${lesson.xp} XP', color: AppColors.amber, icon: Icons.bolt),
                if (completed)
                  const Pill('Completed', color: AppColors.emerald, icon: Icons.check_circle),
              ],
            ),
            const _Section(icon: Icons.lightbulb_outline, title: 'Core concept'),
            LessonMarkdown(data: lesson.concept),
            const _Section(icon: Icons.schema_outlined, title: 'Architecture flow'),
            FlowCard(flow: lesson.flow, accent: accent),
            _Section(
              icon: Icons.terminal,
              title: lesson.code.length == 1 ? 'Code example' : 'Code examples',
            ),
            for (final (i, sample) in lesson.code.indexed) ...[
              if (i > 0) const SizedBox(height: 20),
              CodeBlock(sample: sample),
            ],
            const _Section(icon: Icons.warning_amber_rounded, title: 'Common pitfalls'),
            _BulletCard(items: lesson.pitfalls, icon: Icons.close_rounded, color: AppColors.rose),
            const _Section(icon: Icons.checklist_rounded, title: 'Key takeaways'),
            _BulletCard(items: lesson.takeaways, icon: Icons.check_rounded, color: AppColors.emerald),
            const _Section(icon: Icons.quiz_outlined, title: 'Knowledge check'),
            KnowledgeCheck(key: ValueKey('quiz-${lesson.id}'), lesson: lesson),
            const _Section(icon: Icons.sticky_note_2_outlined, title: 'My notes'),
            LessonNotes(key: ValueKey('notes-${lesson.id}'), lessonId: lesson.id),
            const SizedBox(height: 28),
            if (!completed)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.emerald),
                  onPressed: () => _complete(lesson),
                  icon: const Icon(Icons.task_alt),
                  label: Text('Mark complete · +${lesson.xp} XP'),
                ),
              )
            else if (next != null)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => context.pushReplacement(Routes.lesson(next.id)),
                  icon: const Icon(Icons.arrow_forward),
                  label: Text('Next: ${next.title}', overflow: TextOverflow.ellipsis),
                ),
              )
            else
              const FeatureTile(
                icon: Icons.emoji_events_outlined,
                color: AppColors.emerald,
                title: 'You finished the whole curriculum',
                description: 'Now build the portfolio projects and prepare for interviews.',
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => context.canPop()
                    ? context.pop()
                    : context.go(Routes.module(module.id)),
                child: Text('Back to Module ${module.number}'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(top: 32, bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: isDark ? AppColors.indigoLight : AppColors.indigo),
          const SizedBox(width: 8),
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
        ],
      ),
    );
  }
}

class _BulletCard extends StatelessWidget {
  const _BulletCard({required this.items, required this.icon, required this.color});

  final List<String> items;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        children: [
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(icon, size: 18, color: color),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: InlineCodeText(item, style: t.bodyMedium)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
