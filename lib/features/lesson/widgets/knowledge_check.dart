import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/state/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/inline_code_text.dart';
import '../../../data/curriculum/models.dart';

/// Three-question knowledge check. Answers are revealed together on submit;
/// the score is recorded (only improvements pay XP).
class KnowledgeCheck extends ConsumerStatefulWidget {
  const KnowledgeCheck({super.key, required this.lesson});

  final Lesson lesson;

  @override
  ConsumerState<KnowledgeCheck> createState() => _KnowledgeCheckState();
}

class _KnowledgeCheckState extends ConsumerState<KnowledgeCheck> {
  late List<int?> _picked = List.filled(widget.lesson.quiz.length, null);
  bool _submitted = false;

  List<QuizQuestion> get _quiz => widget.lesson.quiz;
  int get _score => [
        for (final (i, q) in _quiz.indexed)
          if (_picked[i] == q.answer) 1,
      ].length;

  void _submit() {
    final notifier = ref.read(progressProvider.notifier);
    final before = ref.read(progressProvider).xp;
    notifier.recordQuiz(widget.lesson.id, _score);
    final gained = ref.read(progressProvider).xp - before;
    setState(() => _submitted = true);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(
          '$_score/${_quiz.length} correct${gained > 0 ? ' · +$gained XP' : ''}',
        ),
      ));
  }

  void _retry() => setState(() {
        _picked = List.filled(_quiz.length, null);
        _submitted = false;
      });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final best = ref.watch(progressProvider.select((p) => p.quizBest[widget.lesson.id]));
    final allAnswered = !_picked.contains(null);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (best != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text('Best score: $best/${_quiz.length}', style: t.labelMedium),
          ),
        for (final (i, q) in _quiz.indexed) ...[
          _QuestionCard(
            number: i + 1,
            question: q,
            picked: _picked[i],
            revealed: _submitted,
            onPick: (o) => setState(() => _picked[i] = o),
          ),
          const SizedBox(height: 12),
        ],
        if (_submitted)
          _ResultBanner(score: _score, total: _quiz.length, onRetry: _retry)
        else
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: allAnswered ? _submit : null,
              icon: const Icon(Icons.fact_check_outlined),
              label: Text(allAnswered ? 'Check answers' : 'Answer all ${_quiz.length} questions'),
            ),
          ),
      ],
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.number,
    required this.question,
    required this.picked,
    required this.revealed,
    required this.onPick,
  });

  final int number;
  final QuizQuestion question;
  final int? picked;
  final bool revealed;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final forge = context.forge;
    final outline = Theme.of(context).colorScheme.outline;
    final correct = picked == question.answer;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('QUESTION $number', style: t.labelSmall?.copyWith(letterSpacing: 1.1)),
            const SizedBox(height: 6),
            InlineCodeText(question.prompt, style: t.titleSmall),
            const SizedBox(height: 10),
            for (final (o, option) in question.options.indexed) ...[
              Builder(builder: (context) {
                final isPicked = picked == o;
                final isAnswer = o == question.answer;
                Color border = outline;
                Color? fill;
                IconData icon = isPicked ? Icons.radio_button_checked : Icons.radio_button_off;
                Color iconColor = isPicked ? AppColors.indigo : forge.textMuted;
                if (revealed && isAnswer) {
                  border = AppColors.emerald;
                  fill = AppColors.emerald.withValues(alpha: 0.12);
                  icon = Icons.check_circle;
                  iconColor = AppColors.emerald;
                } else if (revealed && isPicked) {
                  border = AppColors.rose;
                  fill = AppColors.rose.withValues(alpha: 0.10);
                  icon = Icons.cancel;
                  iconColor = AppColors.rose;
                } else if (isPicked) {
                  border = AppColors.indigo;
                  fill = AppColors.indigo.withValues(alpha: 0.10);
                }
                return Semantics(
                  selected: isPicked,
                  button: true,
                  child: Material(
                    color: fill ?? Colors.transparent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(color: border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: revealed ? null : () => onPick(o),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(icon, size: 20, color: iconColor),
                            const SizedBox(width: 10),
                            Expanded(child: InlineCodeText(option, style: t.bodyMedium)),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 8),
            ],
            if (revealed)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 2),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: forge.surfaceHigh,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(
                      text: correct ? 'Correct. ' : 'Not quite. ',
                      style: t.labelLarge?.copyWith(
                        color: correct ? AppColors.emerald : AppColors.rose,
                      ),
                    ),
                    for (final (s, isCode) in InlineCodeText.segments(question.explanation))
                      TextSpan(
                        text: s,
                        style: isCode
                            ? AppTypography.mono(size: 13, color: t.bodyMedium?.color)
                                .copyWith(backgroundColor: Theme.of(context).colorScheme.outline)
                            : t.bodyMedium,
                      ),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ResultBanner extends StatelessWidget {
  const _ResultBanner({required this.score, required this.total, required this.onRetry});

  final int score;
  final int total;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final perfect = score == total;
    final color = perfect ? AppColors.emerald : AppColors.amber;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(perfect ? Icons.emoji_events_outlined : Icons.refresh, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              perfect ? 'Perfect score — $score/$total.' : 'You scored $score/$total. Review and retry.',
              style: t.titleSmall,
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}
