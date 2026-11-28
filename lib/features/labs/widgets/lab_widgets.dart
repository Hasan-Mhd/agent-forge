import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../debugger/lint.dart';

/// Standard lab page: app bar + scrollable body with an intro card.
class LabScaffold extends StatelessWidget {
  const LabScaffold({
    super.key,
    required this.title,
    required this.intro,
    required this.color,
    required this.children,
    this.actions,
  });

  final String title;
  final String intro;
  final Color color;
  final List<Widget> children;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title), actions: actions),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
          children: [
            IntroCard(text: intro, color: color),
            const SizedBox(height: 16),
            ...children,
          ],
        ),
      ),
    );
  }
}

class IntroCard extends StatelessWidget {
  const IntroCard({super.key, required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.science_outlined, color: color, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: Theme.of(context).textTheme.bodyMedium)),
          ],
        ),
      );
}

/// Section heading inside a lab.
class LabSection extends StatelessWidget {
  const LabSection(this.title, {super.key, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(title.toUpperCase(),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(letterSpacing: 1.2)),
            ),
            ?trailing,
          ],
        ),
      );
}

/// Multi-line monospace editor used for prompts and JSON.
class CodeField extends StatelessWidget {
  const CodeField({
    super.key,
    required this.controller,
    this.onChanged,
    this.minLines = 8,
    this.maxLines = 16,
  });

  final TextEditingController controller;
  final ValueChanged<String>? onChanged;
  final int minLines;
  final int maxLines;

  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        onChanged: onChanged,
        minLines: minLines,
        maxLines: maxLines,
        keyboardType: TextInputType.multiline,
        autocorrect: false,
        enableSuggestions: false,
        style: AppTypography.mono(size: 12.5, height: 1.45, color: const Color(0xFFDCE2F0)),
        decoration: InputDecoration(
          filled: true,
          fillColor: context.forge.codeBackground,
          contentPadding: const EdgeInsets.all(14),
        ),
      );
}

/// Renders linter output, errors first.
class DiagnosticsList extends StatelessWidget {
  const DiagnosticsList({super.key, required this.result, this.emptyText = 'No issues found.'});

  final LintResult result;
  final String emptyText;

  static (IconData, Color, String) style(Severity s) => switch (s) {
        Severity.error => (Icons.error_outline, AppColors.rose, 'Error'),
        Severity.warning => (Icons.warning_amber_rounded, AppColors.amber, 'Warning'),
        Severity.tip => (Icons.lightbulb_outline, AppColors.sky, 'Tip'),
      };

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final items = [...result.diagnostics]..sort((a, b) => a.severity.index.compareTo(b.severity.index));
    if (items.isEmpty) {
      return Row(
        children: [
          const Icon(Icons.check_circle, color: AppColors.emerald, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(emptyText, style: t.bodyMedium)),
        ],
      );
    }
    return Column(
      children: [
        for (final d in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Builder(builder: (context) {
              final (icon, color, label) = style(d.severity);
              return Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: color.withValues(alpha: 0.35)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, color: color, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$label${d.line == null ? '' : ' · line ${d.line}'} · ${d.rule}',
                            style: t.labelSmall?.copyWith(color: color),
                          ),
                          const SizedBox(height: 2),
                          Text(d.message, style: t.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface,
                          )),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
      ],
    );
  }
}

/// Green success banner shown when a challenge is solved.
class SuccessBanner extends StatelessWidget {
  const SuccessBanner({super.key, required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.emerald.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.emerald.withValues(alpha: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.verified, color: AppColors.emerald),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: t.titleSmall),
                const SizedBox(height: 2),
                Text(body, style: t.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Labelled slider row: label + current value on top, slider below.
class LabeledSlider extends StatelessWidget {
  const LabeledSlider({
    super.key,
    required this.label,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.divisions,
    this.help,
  });

  final String label;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final String? help;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: t.labelLarge)),
            Text(valueLabel, style: AppTypography.mono(size: 13, weight: FontWeight.w700)),
          ],
        ),
        if (help != null) Text(help!, style: t.bodySmall),
        Slider(
          value: value.clamp(min, max),
          min: min,
          max: max,
          divisions: divisions,
          label: valueLabel,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

/// Shows "+N XP" feedback after a one-time award.
void showXpSnack(BuildContext context, String message, int gained) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(gained > 0 ? '$message · +$gained XP' : message)));
}
