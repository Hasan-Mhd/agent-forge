import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../labs/widgets/lab_widgets.dart';
import '../projects/widgets/arch_diagram.dart';
import '../roadmap/module_screen.dart';
import 'data/system_design.dart';

class DesignListScreen extends StatelessWidget {
  const DesignListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return LabScaffold(
      title: 'System Design',
      color: AppColors.emerald,
      intro: 'Practise out loud: clarify requirements, sketch the architecture, then compare with the reference. '
          'Answers are folded so you can try first.',
      children: [
        for (final (i, c) in designCases.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                leading: CircleAvatar(
                  backgroundColor: AppColors.emerald.withValues(alpha: 0.15),
                  child: Text('${i + 1}', style: t.labelLarge?.copyWith(color: AppColors.emerald)),
                ),
                title: Text(c.title, style: t.titleSmall),
                subtitle: Text(c.prompt, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.bodySmall),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(Routes.designCase(c.id)),
              ),
            ),
          ),
      ],
    );
  }
}

class DesignCaseScreen extends StatelessWidget {
  const DesignCaseScreen({super.key, required this.caseId});

  final String caseId;

  @override
  Widget build(BuildContext context) {
    final c = designCases.where((d) => d.id == caseId).firstOrNull;
    if (c == null) return const NotFoundScreen(what: 'case study');
    final t = Theme.of(context).textTheme;

    Widget bullets(List<String> items, IconData icon, Color color) => Column(
          children: [
            for (final s in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 16, color: color)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(s, style: t.bodyMedium)),
                  ],
                ),
              ),
          ],
        );

    Widget fold(String title, IconData icon, Widget child) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Card(
            clipBehavior: Clip.antiAlias,
            child: ExpansionTile(
              shape: const Border(),
              leading: Icon(icon, color: AppColors.emerald),
              title: Text(title, style: t.titleSmall),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: [child],
            ),
          ),
        );

    return Scaffold(
      appBar: AppBar(title: Text(c.title)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.emerald.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.emerald.withValues(alpha: 0.4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('THE PROMPT', style: t.labelSmall?.copyWith(color: AppColors.emerald, letterSpacing: 1.1)),
                const SizedBox(height: 6),
                Text('"${c.prompt}"', style: t.titleMedium),
              ],
            ),
          ),
          const LabSection('1 · Clarify requirements'),
          Text('Functional', style: t.labelLarge),
          const SizedBox(height: 6),
          bullets(c.functional, Icons.check, AppColors.emerald),
          const SizedBox(height: 6),
          Text('Non-functional', style: t.labelLarge),
          const SizedBox(height: 6),
          bullets(c.nonFunctional, Icons.speed, AppColors.amber),
          const LabSection('2 · Reference design (try yours first)'),
          fold('Architecture', Icons.account_tree_outlined, ArchDiagram(layers: c.architecture)),
          fold(
            'Key components',
            Icons.widgets_outlined,
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final (name, why) in c.components)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: '$name — ', style: t.labelLarge),
                      TextSpan(text: why, style: t.bodyMedium),
                    ])),
                  ),
              ],
            ),
          ),
          fold('Bottlenecks & scaling', Icons.speed, bullets(c.bottlenecks, Icons.trending_up, AppColors.amber)),
          fold('Evals & monitoring', Icons.fact_check_outlined, bullets(c.evals, Icons.rule, AppColors.sky)),
          fold('Trade-offs', Icons.balance, bullets(c.tradeoffs, Icons.compare_arrows, AppColors.indigoLight)),
          fold('Likely follow-up questions', Icons.forum_outlined,
              bullets(c.followUps, Icons.help_outline, context.forge.textMuted)),
        ],
      ),
    );
  }
}
