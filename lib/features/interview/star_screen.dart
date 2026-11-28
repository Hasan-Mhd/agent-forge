import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/widgets.dart';
import '../../data/persistence/progress_repository.dart';
import '../labs/widgets/lab_widgets.dart';
import '../lesson/widgets/code_block.dart';
import 'data/behavioral.dart';
import '../../core/widgets/responsive.dart';

String starStoryId(String questionId) => 'star-$questionId';

class StarListScreen extends ConsumerWidget {
  const StarListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stories = {for (final s in ref.watch(starStoriesProvider)) s.questionId: s};
    final t = Theme.of(context).textTheme;
    return LabScaffold(
      title: 'STAR Story Builder',
      color: AppColors.sky,
      intro: 'Prepare one story per question using Situation, Task, Action, Result. Aim for 60–90 seconds spoken: '
          'most of it on your actions, ending with a measurable result. Stories stay on this device.',
      children: [
        Pill('${stories.length}/${behavioralQuestions.length} drafted', color: AppColors.sky, icon: Icons.auto_stories_outlined),
        const SizedBox(height: 12),
        for (final q in behavioralQuestions)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                leading: Icon(
                  stories.containsKey(q.id) ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: stories.containsKey(q.id) ? AppColors.emerald : AppColors.sky,
                ),
                title: Text(q.question, style: t.titleSmall),
                subtitle: Text(q.assesses, style: t.bodySmall),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => ReadableWidth(child: StarEditorScreen(question: q))),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class StarEditorScreen extends ConsumerStatefulWidget {
  const StarEditorScreen({super.key, required this.question});

  final BehavioralQuestion question;

  @override
  ConsumerState<StarEditorScreen> createState() => _StarEditorScreenState();
}

class _StarEditorScreenState extends ConsumerState<StarEditorScreen> {
  static const _fields = [
    ('Situation', 'Context in 1–2 sentences: team, product, stakes.'),
    ('Task', 'Your specific responsibility or the problem you owned.'),
    ('Action', 'What YOU did, step by step — decisions, trade-offs, tools. The longest part.'),
    ('Result', 'Measurable outcome (numbers), what you learned, what changed afterwards.'),
  ];

  late final List<TextEditingController> _c;

  @override
  void initState() {
    super.initState();
    final existing = ref
        .read(starStoriesProvider)
        .where((s) => s.questionId == widget.question.id)
        .firstOrNull;
    _c = [
      TextEditingController(text: existing?.situation ?? ''),
      TextEditingController(text: existing?.task ?? ''),
      TextEditingController(text: existing?.action ?? ''),
      TextEditingController(text: existing?.result ?? ''),
    ];
  }

  @override
  void dispose() {
    for (final c in _c) {
      c.dispose();
    }
    super.dispose();
  }

  int get _words => _c.fold(0, (s, c) => s + c.text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length);

  String get _asText => [
        for (final (i, f) in _fields.indexed)
          if (_c[i].text.trim().isNotEmpty) '${f.$1}: ${_c[i].text.trim()}',
      ].join('\n\n');

  void _save() {
    FocusScope.of(context).unfocus();
    ref.read(starStoriesProvider.notifier).save(StarStory(
          id: starStoryId(widget.question.id),
          questionId: widget.question.id,
          situation: _c[0].text.trim(),
          task: _c[1].text.trim(),
          action: _c[2].text.trim(),
          result: _c[3].text.trim(),
        ));
    ref.read(progressProvider.notifier).registerActivity();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Story saved on this device')));
  }

  void _delete() {
    ref.read(starStoriesProvider.notifier).delete(starStoryId(widget.question.id));
    for (final c in _c) {
      c.clear();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.question;
    final complete = _c.every((c) => c.text.trim().isNotEmpty);
    final hasNumber = RegExp(r'\d').hasMatch(_c[3].text);
    final seconds = (_words / 2.5).round(); // ~150 spoken words per minute
    return LabScaffold(
      title: 'STAR story',
      color: AppColors.sky,
      intro: q.question,
      children: [
        FeatureTile(
          icon: Icons.tips_and_updates_outlined,
          color: AppColors.amber,
          title: 'Assesses: ${q.assesses}',
          description: q.tip,
        ),
        for (final (i, f) in _fields.indexed) ...[
          LabSection(f.$1),
          TextField(
            controller: _c[i],
            minLines: i == 2 ? 4 : 2,
            maxLines: 10,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(hintText: f.$2),
            onChanged: (_) => setState(() {}),
          ),
        ],
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          Pill('$_words words · ~${seconds}s spoken', color: AppColors.sky, icon: Icons.record_voice_over_outlined),
          if (_c[3].text.isNotEmpty)
            Pill(hasNumber ? 'Result is quantified' : 'Add a number to the result',
                color: hasNumber ? AppColors.emerald : AppColors.amber,
                icon: hasNumber ? Icons.check : Icons.info_outline),
          if (seconds > 120) const Pill('Over 2 min — trim the situation', color: AppColors.amber, icon: Icons.timer),
        ]),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _c.any((c) => c.text.trim().isNotEmpty) ? _save : null,
                icon: const Icon(Icons.save_outlined),
                label: Text(complete ? 'Save story' : 'Save draft'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.outlined(
              tooltip: 'Copy story',
              onPressed: _asText.isEmpty ? null : () => copyToClipboard(context, _asText, what: 'Story'),
              icon: const Icon(Icons.copy_rounded),
            ),
            const SizedBox(width: 8),
            IconButton.outlined(
              tooltip: 'Delete story',
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ],
    );
  }
}
