import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../data/project_models.dart';

/// Colour, icon and label per node kind (also used for the legend).
(Color, IconData, String) nodeStyle(NodeKind k) => switch (k) {
      NodeKind.source => (AppColors.sky, Icons.input, 'Input'),
      NodeKind.process => (AppColors.indigo, Icons.settings_suggest_outlined, 'Logic'),
      NodeKind.llm => (const Color(0xFF8B5CF6), Icons.auto_awesome, 'LLM'),
      NodeKind.store => (AppColors.emerald, Icons.storage, 'Data / API'),
      NodeKind.human => (AppColors.amber, Icons.person_outline, 'Human'),
      NodeKind.output => (const Color(0xFF14B8A6), Icons.output, 'Output'),
      NodeKind.guard => (AppColors.rose, Icons.shield_outlined, 'Guard'),
    };

/// Top-to-bottom node-flow diagram: layers of nodes joined by labelled arrows.
/// Nodes in a layer share the row and wrap on narrow screens.
class ArchDiagram extends StatelessWidget {
  const ArchDiagram({super.key, required this.layers, this.showLegend = true});

  final List<ArchLayer> layers;
  final bool showLegend;

  @override
  Widget build(BuildContext context) {
    final kinds = {for (final l in layers) ...l.nodes.map((n) => n.kind)};
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.forge.surfaceHigh.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, layer) in layers.indexed) ...[
            if (i > 0) _Connector(label: layer.edge),
            LayoutBuilder(builder: (context, c) {
              const gap = 8.0;
              final n = layer.nodes.length;
              final ideal = n <= 1 ? c.maxWidth : (c.maxWidth - gap * (n - 1)) / n;
              final width = ideal < 128 ? (c.maxWidth - gap) / 2 : ideal;
              return Wrap(
                alignment: WrapAlignment.center,
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final node in layer.nodes)
                    SizedBox(width: width.clamp(0, c.maxWidth).toDouble(), child: _NodeBox(node: node)),
                ],
              );
            }),
          ],
          if (showLegend) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                for (final k in NodeKind.values.where(kinds.contains))
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: nodeStyle(k).$1, borderRadius: BorderRadius.circular(3)),
                    ),
                    const SizedBox(width: 4),
                    Text(nodeStyle(k).$3, style: t.labelSmall),
                  ]),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _NodeBox extends StatelessWidget {
  const _NodeBox({required this.node});

  final ArchNode node;

  @override
  Widget build(BuildContext context) {
    final (color, icon, _) = nodeStyle(node.kind);
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Expanded(child: Text(node.title, style: t.labelLarge)),
            ],
          ),
          if (node.detail != null) ...[
            const SizedBox(height: 2),
            Text(node.detail!, style: t.bodySmall),
          ],
        ],
      ),
    );
  }
}

class _Connector extends StatelessWidget {
  const _Connector({this.label});

  final String? label;

  @override
  Widget build(BuildContext context) {
    final muted = context.forge.textMuted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.south, size: 18, color: muted),
          if (label != null) ...[
            const SizedBox(width: 4),
            Flexible(
              child: Text(label!, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: muted)),
            ),
          ],
        ],
      ),
    );
  }
}
