import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/curriculum/models.dart';

/// 8-axis skill radar (0..100 per module axis).
class SkillRadar extends StatelessWidget {
  const SkillRadar({super.key, required this.values});

  /// One value per [SkillAxis], in enum order.
  final List<double> values;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final forge = context.forge;
    final grid = Theme.of(context).colorScheme.outline;
    final axes = SkillAxis.values;

    RadarDataSet fixed(double v) => RadarDataSet(
          dataEntries: [for (final _ in axes) RadarEntry(value: v)],
          fillColor: Colors.transparent,
          borderColor: Colors.transparent,
          borderWidth: 0,
          entryRadius: 0,
        );

    return Semantics(
      label: 'Skill radar. ${[
        for (final (i, a) in axes.indexed) '${a.label} ${values[i].round()} percent'
      ].join(', ')}',
      child: AspectRatio(
        aspectRatio: 1.15,
        child: RadarChart(
          RadarChartData(
            radarShape: RadarShape.polygon,
            tickCount: 4,
            ticksTextStyle: const TextStyle(color: Colors.transparent, fontSize: 1),
            tickBorderData: BorderSide(color: grid.withValues(alpha: 0.6)),
            gridBorderData: BorderSide(color: grid.withValues(alpha: 0.8)),
            radarBorderData: BorderSide(color: grid),
            titlePositionPercentageOffset: 0.12,
            titleTextStyle: t.labelSmall?.copyWith(color: forge.textMuted),
            getTitle: (i, _) => RadarChartTitle(text: axes[i].shortLabel),
            radarTouchData: RadarTouchData(enabled: false),
            dataSets: [
              // Invisible 0 and 100 sets pin the scale so an empty radar
              // (all zeros) still draws the full grid.
              fixed(0),
              fixed(100),
              RadarDataSet(
                dataEntries: [for (final v in values) RadarEntry(value: v.clamp(0, 100))],
                fillColor: AppColors.indigo.withValues(alpha: 0.28),
                borderColor: AppColors.indigoLight,
                borderWidth: 2,
                entryRadius: 3,
              ),
            ],
          ),
          duration: const Duration(milliseconds: 400),
        ),
      ),
    );
  }
}
