import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import 'data/qa_bank.dart';

Color difficultyColor(Difficulty d) => switch (d) {
      Difficulty.easy => AppColors.emerald,
      Difficulty.medium => AppColors.amber,
      Difficulty.hard => AppColors.rose,
    };

/// Searchable, filterable interview Q&A bank.
class QaBankScreen extends StatefulWidget {
  const QaBankScreen({super.key});

  @override
  State<QaBankScreen> createState() => _QaBankScreenState();
}

class _QaBankScreenState extends State<QaBankScreen> {
  InterviewCategory? _category;
  Difficulty? _difficulty;
  String _query = '';

  List<InterviewQuestion> get _filtered {
    final q = _query.trim().toLowerCase();
    return qaBank.where((x) {
      if (_category != null && x.category != _category) return false;
      if (_difficulty != null && x.difficulty != _difficulty) return false;
      if (q.isEmpty) return true;
      return '${x.question} ${x.answer} ${x.deepDive}'.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final items = _filtered;
    return Scaffold(
      appBar: AppBar(title: const Text('Q&A Bank')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
        children: [
          TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search questions and answers'),
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: 12),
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
                onSelected: (_) => setState(() => _category = _category == c ? null : c),
              ),
          ]),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final d in Difficulty.values)
              FilterChip(
                label: Text(d.label),
                selected: _difficulty == d,
                onSelected: (_) => setState(() => _difficulty = _difficulty == d ? null : d),
              ),
          ]),
          const SizedBox(height: 12),
          Text('${items.length} questions', style: t.labelMedium),
          const SizedBox(height: 8),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text('No questions match. Try another word or clear the filters.', style: t.bodyMedium),
            ),
          for (final q in items) QaCard(question: q),
        ],
      ),
    );
  }
}

class QaCard extends StatelessWidget {
  const QaCard({super.key, required this.question});

  final InterviewQuestion question;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final q = question;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          shape: const Border(),
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          title: Text(q.question, style: t.titleSmall),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(spacing: 6, runSpacing: 6, children: [
              Pill(q.difficulty.label, color: difficultyColor(q.difficulty)),
              Pill(q.category.short, color: AppColors.indigo),
            ]),
          ),
          children: [
            Text('CONCISE ANSWER', style: t.labelSmall?.copyWith(letterSpacing: 1.1)),
            const SizedBox(height: 4),
            Text(q.answer, style: t.bodyMedium),
            const SizedBox(height: 12),
            Text('DEEP DIVE', style: t.labelSmall?.copyWith(letterSpacing: 1.1)),
            const SizedBox(height: 4),
            Text(q.deepDive, style: t.bodyMedium?.copyWith(color: context.forge.textMuted)),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.amber.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.amber.withValues(alpha: 0.4)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.psychology_alt_outlined, size: 18, color: AppColors.amber),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text.rich(TextSpan(children: [
                      TextSpan(
                        text: 'What they are really testing: ',
                        style: t.labelLarge?.copyWith(color: AppColors.amber),
                      ),
                      TextSpan(text: q.testing, style: t.bodyMedium),
                    ])),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
