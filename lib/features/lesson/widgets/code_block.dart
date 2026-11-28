import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_highlight/flutter_highlight.dart';
import 'package:flutter_highlight/themes/atom-one-dark.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/inline_code_text.dart';
import '../../../data/curriculum/models.dart';

/// Labels shown in the code header for highlight.js language ids.
const _languageLabels = {
  'python': 'Python',
  'typescript': 'TypeScript',
  'javascript': 'JavaScript',
  'json': 'JSON',
  'yaml': 'YAML',
  'bash': 'Bash',
  'sql': 'SQL',
  'dockerfile': 'Dockerfile',
  'markdown': 'Markdown',
};

/// Code theme: atom-one-dark tokens on our own code background, so it sits
/// well on both the dark and light app themes.
final Map<String, TextStyle> _theme = {
  ...atomOneDarkTheme,
  'root': atomOneDarkTheme['root']!.copyWith(backgroundColor: Colors.transparent),
};

/// Copies [text] to the clipboard and confirms with a snackbar.
Future<void> copyToClipboard(BuildContext context, String text, {String what = 'Code'}) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text('$what copied to clipboard'),
      duration: const Duration(seconds: 2),
    ));
}

/// Syntax-highlighted, horizontally scrollable code card with a Copy button.
class CodeBlock extends StatelessWidget {
  const CodeBlock({super.key, required this.sample});

  final CodeSample sample;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final forge = context.forge;
    final code = sample.code.trim();
    final label = _languageLabels[sample.language] ?? sample.language;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(sample.title, style: t.titleSmall),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: forge.codeBackground,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF263049)),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: const Color(0xFF151C2E),
                padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
                child: Row(
                  children: [
                    const Icon(Icons.code, size: 16, color: AppColors.indigoLight),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        sample.filename ?? label,
                        style: AppTypography.mono(size: 12, color: const Color(0xFFB4BCD0)),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (sample.filename != null)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Text(
                          label,
                          style: AppTypography.ui(
                            size: 11,
                            weight: FontWeight.w600,
                            color: const Color(0xFF8C95AD),
                          ),
                        ),
                      ),
                    IconButton(
                      tooltip: 'Copy code',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.copy_rounded, size: 18, color: Color(0xFFB4BCD0)),
                      onPressed: () => copyToClipboard(context, code),
                    ),
                  ],
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(14),
                child: HighlightView(
                  code,
                  language: sample.language,
                  theme: _theme,
                  tabSize: 4,
                  textStyle: AppTypography.mono(size: 12.5, height: 1.5),
                ),
              ),
            ],
          ),
        ),
        if (sample.note != null) ...[
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.tips_and_updates_outlined, size: 16, color: AppColors.amber),
              const SizedBox(width: 8),
              Expanded(child: InlineCodeText(sample.note!, style: t.bodySmall)),
            ],
          ),
        ],
      ],
    );
  }
}
