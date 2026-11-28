import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/state/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/widgets.dart';
import 'architecture/scenarios.dart';
import 'bughunt/traces.dart';
import 'debugger/challenges.dart';
import 'lab_catalog.dart';
import 'rag/rag_docs.dart';

/// Labs hub: the six offline practice tools with progress.
class LabsScreen extends ConsumerWidget {
  const LabsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final awarded = ref.watch(progressProvider.select((p) => p.awarded));
    final values = ref.watch(labValuesProvider);
    final picks = values['arch.picks'];
    final answered = picks is Map ? picks.length : 0;

    int count(Iterable<String> keys) => keys.where(awarded.contains).length;

    String progress(Lab lab) => switch (lab) {
          Lab.debugger => '${count(debugChallenges.map((c) => LabXp.debugKey(c.id)))}/${debugChallenges.length} solved',
          Lab.architecture => '$answered/${archScenarios.length} answered',
          Lab.cost => 'Calculator',
          Lab.rag => '${count(ragDocs.map((d) => LabXp.ragKey(d.id)))}/${ragDocs.length} docs cleared',
          Lab.mcp => awarded.contains(LabXp.mcpKey) ? 'Tool built' : 'Build your tool',
          Lab.bugHunt => '${count(bugTraces.map((b) => LabXp.bugKey(b.id)))}/${bugTraces.length} cases cleared',
        };

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            const TabHeader(
              title: 'Labs',
              subtitle: 'Hands-on practice that runs offline, no API key needed',
            ),
            const SectionLabel('6 interactive labs'),
            for (final lab in Lab.values)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => context.push(Routes.lab(lab.id)),
                    child: FeatureTileBody(
                      icon: lab.icon,
                      color: lab.color,
                      title: lab.title,
                      description: lab.description,
                      trailing: Wrap(spacing: 8, runSpacing: 6, children: [
                        Pill(progress(lab), color: lab.color, icon: Icons.insights),
                        if (lab != Lab.cost)
                          const Pill('XP', color: AppColors.amber, icon: Icons.bolt),
                      ]),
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
