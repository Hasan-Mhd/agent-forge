import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../theme/app_typography.dart';

/// Plain text where `backtick` segments render as inline monospace code.
/// Used for quiz prompts, options, pitfalls and takeaways, which are stored
/// as plain strings rather than Markdown.
class InlineCodeText extends StatelessWidget {
  const InlineCodeText(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  /// Splits [text] into (segment, isCode) pairs. An unmatched trailing
  /// backtick is kept as literal text.
  static List<(String, bool)> segments(String text) {
    final parts = text.split('`');
    if (parts.length.isEven) {
      // Odd number of backticks: re-join the last unmatched piece.
      final tail = parts.removeLast();
      parts[parts.length - 1] = '${parts.last}`$tail';
    }
    return [
      for (final (i, p) in parts.indexed)
        if (p.isNotEmpty) (p, i.isOdd),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final base = style ?? DefaultTextStyle.of(context).style;
    if (!text.contains('`')) return Text(text, style: base);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final code = AppTypography.mono(
      size: (base.fontSize ?? 14) * 0.92,
      color: isDark ? const Color(0xFFF9A8D4) : const Color(0xFFBE185D),
    ).copyWith(backgroundColor: context.forge.surfaceHigh);
    return Text.rich(
      TextSpan(children: [
        for (final (s, isCode) in segments(text))
          TextSpan(text: s, style: isCode ? code : null),
      ]),
      style: base,
    );
  }
}
