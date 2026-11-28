import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../data/curriculum/models.dart';
import 'code_block.dart';

/// The lesson's architecture flow, drawn as a monospace diagram card.
///
/// Diagrams are authored at ≤ 46 columns; the font size is fitted to the
/// available width so they never wrap, with horizontal scroll as a fallback.
class FlowCard extends StatelessWidget {
  const FlowCard({super.key, required this.flow, required this.accent});

  final FlowDiagram flow;
  final Color accent;

  static const _columns = 46;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final diagram = flow.diagram.replaceFirst(RegExp(r'^\n'), '').trimRight();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.schema_outlined, size: 18, color: accent),
                const SizedBox(width: 8),
                Expanded(child: Text(flow.title, style: t.titleSmall)),
                IconButton(
                  tooltip: 'Copy diagram',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  onPressed: () => copyToClipboard(context, diagram, what: 'Diagram'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: context.forge.codeBackground,
                borderRadius: BorderRadius.circular(12),
              ),
              child: LayoutBuilder(builder: (context, c) {
                // JetBrains Mono glyphs are 0.6 em wide.
                final fitted = (c.maxWidth / (_columns * 0.6)).clamp(8.0, 13.0);
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Text(
                    diagram,
                    softWrap: false,
                    style: AppTypography.mono(
                      size: fitted,
                      height: 1.35,
                      color: const Color(0xFFC7CEE0),
                    ),
                  ),
                );
              }),
            ),
            if (flow.caption != null) ...[
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline, size: 16, color: AppColors.sky.withValues(alpha: 0.9)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(flow.caption!, style: t.bodySmall)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
