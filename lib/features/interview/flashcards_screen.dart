import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/day.dart';
import '../../data/models/srs.dart';
import 'data/qa_bank.dart';
import 'qa_bank_screen.dart';

String intervalLabel(int days) => switch (days) {
      0 => '<1d',
      < 30 => '${days}d',
      < 365 => '${(days / 30).round()}mo',
      _ => '${(days / 365).toStringAsFixed(1)}y',
    };

/// New cards introduced per day.
const newCardsPerDay = 10;

/// Builds today's queue: due reviews first (most overdue first), then up to
/// [newPerSession] unseen cards in bank order.
List<InterviewQuestion> buildQueue(
  Map<String, SrsCard> srs,
  int today, {
  InterviewCategory? category,
  int newPerSession = 10,
}) {
  final pool = qaBank.where((q) => category == null || q.category == category);
  final due = pool.where((q) => srs[q.id]?.dueDay != null && srs[q.id]!.isDue(today)).toList()
    ..sort((a, b) => srs[a.id]!.dueDay!.compareTo(srs[b.id]!.dueDay!));
  final fresh = pool.where((q) => srs[q.id] == null).take(newPerSession);
  return [...due, ...fresh];
}

class FlashcardsScreen extends ConsumerStatefulWidget {
  const FlashcardsScreen({super.key});

  @override
  ConsumerState<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends ConsumerState<FlashcardsScreen> {
  InterviewCategory? _category;
  bool _flipped = false;
  int _reviewed = 0;

  static const _newKey = 'srs.new';

  /// New cards already introduced today.
  int _introducedToday(int today, {bool watch = true}) {
    final values = watch ? ref.watch(labValuesProvider) : ref.read(labValuesProvider);
    final raw = values[_newKey];
    return raw is Map && raw['day'] == today ? (raw['n'] as num).toInt() : 0;
  }

  void _grade(InterviewQuestion q, SrsGrade g) {
    final today = ref.read(todayProvider)();
    if (ref.read(srsProvider)[q.id] == null) {
      ref.read(labValuesProvider.notifier).set(_newKey, {'day': today, 'n': _introducedToday(today, watch: false) + 1});
    }
    ref.read(srsProvider.notifier).review(q.id, g);
    setState(() {
      _flipped = false;
      _reviewed++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final srs = ref.watch(srsProvider);
    final today = ref.watch(todayProvider)();
    final newLeft = (newCardsPerDay - _introducedToday(today)).clamp(0, newCardsPerDay);
    final queue = buildQueue(srs, today, category: _category, newPerSession: newLeft);
    final pool = qaBank.where((q) => _category == null || q.category == _category).toList();
    int count(Mastery m) => pool.where((q) => (srs[q.id] ?? const SrsCard()).mastery == m).length;

    return Scaffold(
      appBar: AppBar(title: const Text('Flashcards')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(
              label: const Text('All'),
              selected: _category == null,
              onSelected: (_) => setState(() => _category = null),
            ),
            for (final c in InterviewCategory.values)
              ChoiceChip(
                label: Text(c.short),
                selected: _category == c,
                onSelected: (_) => setState(() {
                  _category = c;
                  _flipped = false;
                }),
              ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            _Stat('New', count(Mastery.fresh), AppColors.sky),
            _Stat('Learning', count(Mastery.learning), AppColors.amber),
            _Stat('Reviewing', count(Mastery.reviewing), AppColors.indigo),
            _Stat('Mastered', count(Mastery.mastered), AppColors.emerald),
          ]),
          const SizedBox(height: 16),
          if (queue.isEmpty)
            _CaughtUp(srs: srs, pool: pool, today: today, reviewed: _reviewed)
          else ...[
            Text('${queue.length} in today\'s queue · $_reviewed reviewed this session', style: t.labelMedium),
            const SizedBox(height: 10),
            _Card(
              question: queue.first,
              flipped: _flipped,
              onFlip: () => setState(() => _flipped = !_flipped),
            ),
            const SizedBox(height: 14),
            if (!_flipped)
              FilledButton.icon(
                onPressed: () => setState(() => _flipped = true),
                icon: const Icon(Icons.flip),
                label: const Text('Show answer'),
              )
            else
              Row(
                children: [
                  for (final g in SrsGrade.values) ...[
                    if (g != SrsGrade.again) const SizedBox(width: 8),
                    Expanded(
                      child: _GradeButton(
                        grade: g,
                        next: intervalLabel((srs[queue.first.id] ?? const SrsCard()).review(g, today).intervalDays),
                        onTap: () => _grade(queue.first, g),
                      ),
                    ),
                  ],
                ],
              ),
          ],
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.color);

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          children: [
            Text('$value', style: Theme.of(context).textTheme.titleLarge?.copyWith(color: color)),
            Text(label, style: Theme.of(context).textTheme.labelSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.question, required this.flipped, required this.onFlip});

  final InterviewQuestion question;
  final bool flipped;
  final VoidCallback onFlip;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final q = question;
    return Semantics(
      button: true,
      label: flipped ? 'Answer card. Tap to show the question.' : 'Question card. Tap to show the answer.',
      child: GestureDetector(
        onTap: onFlip,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: ScaleTransition(scale: Tween(begin: 0.96, end: 1.0).animate(anim), child: child),
          ),
          child: Container(
            key: ValueKey('${q.id}-$flipped'),
            constraints: const BoxConstraints(minHeight: 260),
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: flipped ? AppColors.indigo.withValues(alpha: 0.10) : Theme.of(context).cardTheme.color,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: flipped ? AppColors.indigo : Theme.of(context).colorScheme.outline),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(spacing: 6, children: [
                  Pill(q.difficulty.label, color: difficultyColor(q.difficulty)),
                  Pill(q.category.short, color: AppColors.indigo),
                ]),
                const SizedBox(height: 16),
                if (!flipped) ...[
                  Text(q.question, style: t.titleLarge),
                  const SizedBox(height: 16),
                  Text('Answer out loud, then tap to check.', style: t.bodySmall),
                ] else ...[
                  Text(q.answer, style: t.bodyLarge),
                  const SizedBox(height: 12),
                  Text('Tested: ${q.testing}', style: t.bodySmall?.copyWith(color: context.forge.textMuted)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GradeButton extends StatelessWidget {
  const _GradeButton({required this.grade, required this.next, required this.onTap});

  final SrsGrade grade;
  final String next;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (grade) {
      SrsGrade.again => ('Again', AppColors.rose),
      SrsGrade.hard => ('Hard', AppColors.amber),
      SrsGrade.good => ('Good', AppColors.emerald),
      SrsGrade.easy => ('Easy', AppColors.sky),
    };
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        side: BorderSide(color: color),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      ),
      onPressed: onTap,
      child: Column(
        children: [
          Text(label, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: color)),
          Text(next, style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}

class _CaughtUp extends StatelessWidget {
  const _CaughtUp({required this.srs, required this.pool, required this.today, required this.reviewed});

  final Map<String, SrsCard> srs;
  final List<InterviewQuestion> pool;
  final int today;
  final int reviewed;

  @override
  Widget build(BuildContext context) {
    final next = pool
        .map((q) => srs[q.id]?.dueDay)
        .whereType<int>()
        .where((d) => d > today)
        .fold<int?>(null, (m, d) => m == null || d < m ? d : m);
    final when = next == null ? null : Day.toDate(next);
    return FeatureTile(
      icon: Icons.celebration_outlined,
      color: AppColors.emerald,
      title: 'All caught up',
      description: [
        if (reviewed > 0) 'You reviewed $reviewed cards this session.',
        if (when != null)
          'Next review: ${when.year}-${when.month.toString().padLeft(2, '0')}-${when.day.toString().padLeft(2, '0')}.',
        'Up to $newCardsPerDay new cards unlock each day — come back tomorrow to keep your streak.',
      ].join(' '),
    );
  }
}
