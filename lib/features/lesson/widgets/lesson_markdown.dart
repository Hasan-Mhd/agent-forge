import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';

/// Renders lesson Markdown (headings, lists, tables, inline code, links)
/// with the AgentForge type scale.
class LessonMarkdown extends StatelessWidget {
  const LessonMarkdown({super.key, required this.data});

  final String data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = theme.textTheme;
    final forge = context.forge;
    final isDark = theme.brightness == Brightness.dark;
    final body = t.bodyLarge!.copyWith(fontSize: 15.5, height: 1.65);

    final sheet = MarkdownStyleSheet.fromTheme(theme).copyWith(
      p: body,
      pPadding: const EdgeInsets.only(bottom: 4),
      h2: t.headlineSmall,
      h2Padding: const EdgeInsets.only(top: 8, bottom: 2),
      h3: t.titleLarge?.copyWith(color: isDark ? AppColors.indigoLight : AppColors.indigo),
      h3Padding: const EdgeInsets.only(top: 12),
      strong: body.copyWith(fontWeight: FontWeight.w700),
      em: body.copyWith(fontStyle: FontStyle.italic),
      listBullet: body,
      listIndent: 22,
      blockSpacing: 12,
      code: AppTypography.mono(
        size: 13.5,
        color: isDark ? const Color(0xFFF9A8D4) : const Color(0xFFBE185D),
      ).copyWith(backgroundColor: forge.surfaceHigh),
      codeblockDecoration: BoxDecoration(
        color: forge.codeBackground,
        borderRadius: BorderRadius.circular(12),
      ),
      codeblockPadding: const EdgeInsets.all(12),
      tableHead: t.labelLarge,
      tableBody: t.bodyMedium,
      tableBorder: TableBorder.all(color: theme.colorScheme.outline, width: 1),
      tableHeadAlign: TextAlign.left,
      tableCellsPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      tableColumnWidth: const FlexColumnWidth(),
      blockquoteDecoration: BoxDecoration(
        color: AppColors.amber.withValues(alpha: 0.10),
        border: const Border(left: BorderSide(color: AppColors.amber, width: 3)),
      ),
      a: body.copyWith(
        color: isDark ? AppColors.indigoLight : AppColors.indigo,
        decoration: TextDecoration.underline,
      ),
    );

    return MarkdownBody(
      data: data.trim(),
      styleSheet: sheet,
      onTapLink: (text, href, title) {
        final uri = href == null ? null : Uri.tryParse(href);
        if (uri != null && uri.scheme == 'https') {
          launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      },
    );
  }
}
