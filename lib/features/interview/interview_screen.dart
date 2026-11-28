import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/state/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/widgets.dart';
import '../../data/models/srs.dart';
import 'data/behavioral.dart';
import 'data/qa_bank.dart';
import 'data/system_design.dart';

/// Interview tab: the prep hub.
class InterviewScreen extends ConsumerWidget {
  const InterviewScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final srs = ref.watch(srsProvider);
    final today = ref.watch(todayProvider)();
    final due = qaBank.where((q) => (srs[q.id] ?? const SrsCard()).isDue(today)).length;
    final mastered = qaBank.where((q) => srs[q.id]?.mastery == Mastery.mastered).length;
    final stories = ref.watch(starStoriesProvider).length;
    final history = ref.watch(labValuesProvider)['mock.history'];
    final best = history is List && history.isNotEmpty
        ? history.map((h) => ((h as Map)['score'] as num).toInt()).reduce((a, b) => a > b ? a : b)
        : null;

    final sections = <(IconData, Color, String, String, String, Widget?)>[
      (
        Icons.quiz_outlined,
        AppColors.indigo,
        'Q&A Bank · ${qaBank.length} questions',
        'LLM & RAG, frameworks & MCP, production & security, automation ROI — with what interviewers are really testing.',
        Routes.prep('qa'),
        null,
      ),
      (
        Icons.architecture,
        AppColors.emerald,
        'System Design · ${designCases.length} case studies',
        'Requirements, architecture, bottlenecks, evals and trade-offs for real agent systems at scale.',
        Routes.prep('design'),
        null,
      ),
      (
        Icons.style_outlined,
        AppColors.amber,
        'Flashcards · spaced repetition',
        'Flip the Q&A bank as cards and grade Again / Hard / Good / Easy; reviews are scheduled for you.',
        Routes.prep('flashcards'),
        Wrap(spacing: 8, runSpacing: 6, children: [
          Pill('$due due', color: AppColors.amber, icon: Icons.schedule),
          Pill('$mastered mastered', color: AppColors.emerald, icon: Icons.workspace_premium_outlined),
        ]),
      ),
      (
        Icons.edit_note,
        AppColors.sky,
        'STAR Story Builder',
        '${behavioralQuestions.length} behavioural questions with a Situation-Task-Action-Result template saved on device.',
        Routes.prep('star'),
        Pill('$stories/${behavioralQuestions.length} stories', color: AppColors.sky, icon: Icons.auto_stories_outlined),
      ),
      (
        Icons.timer_outlined,
        AppColors.rose,
        'Timed Mock Interview',
        '10 mixed conceptual, debugging and architecture questions against the clock, with a readiness score.',
        Routes.prep('mock'),
        best == null ? null : Pill('Best $best/100', color: AppColors.rose, icon: Icons.emoji_events_outlined),
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            const TabHeader(title: 'Interview Prep', subtitle: 'Walk into AI engineer interviews ready'),
            const SectionLabel('Prep hub'),
            for (final (icon, color, title, desc, route, trailing) in sections)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => context.push(route),
                    child: FeatureTileBody(
                      icon: icon,
                      color: color,
                      title: title,
                      description: desc,
                      trailing: trailing,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
