import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/state/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../../labs/widgets/lab_widgets.dart';
import 'mock_interview.dart';

/// Builds sessions; overridable in tests for a deterministic order.
final mockSessionBuilderProvider = Provider<List<MockQuestion> Function()>(
  (ref) => () => buildSession(math.Random()),
);

enum _Phase { intro, running, results }

class MockScreen extends ConsumerStatefulWidget {
  const MockScreen({super.key});

  @override
  ConsumerState<MockScreen> createState() => _MockScreenState();
}

class _MockScreenState extends ConsumerState<MockScreen> {
  static const _historyKey = 'mock.history';

  _Phase _phase = _Phase.intro;
  List<MockQuestion> _questions = const [];
  List<int?> _answers = const [];
  int _index = 0;
  int _left = MockConfig.secondsPerQuestion;
  int _used = 0;
  Timer? _timer;
  MockResult? _result;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _start() {
    final qs = ref.read(mockSessionBuilderProvider)();
    setState(() {
      _questions = qs;
      _answers = List.filled(qs.length, null);
      _index = 0;
      _used = 0;
      _phase = _Phase.running;
    });
    _startClock();
  }

  void _startClock() {
    _timer?.cancel();
    _left = MockConfig.secondsPerQuestion;
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        _left--;
        _used++;
      });
      if (_left <= 0) _next(); // time is up: unanswered
    });
  }

  void _next() {
    if (_index < _questions.length - 1) {
      setState(() => _index++);
      _startClock();
    } else {
      _finish();
    }
  }

  void _finish() {
    _timer?.cancel();
    final r = MockResult(_questions, _answers, secondsUsed: _used);
    final today = ref.read(todayProvider)();
    final raw = ref.read(labValuesProvider)[_historyKey];
    final history = [r.toSummaryJson(today), if (raw is List) ...raw].take(10).toList();
    ref.read(labValuesProvider.notifier).set(_historyKey, history);
    ref.read(progressProvider.notifier).registerActivity();
    setState(() {
      _result = r;
      _phase = _Phase.results;
    });
  }

  Future<bool> _confirmQuit() async {
    if (_phase != _Phase.running) return true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Quit the mock interview?'),
        content: const Text('Your answers so far will not be scored.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep going')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Quit')),
        ],
      ),
    );
    return ok == true;
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _phase != _Phase.running,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _confirmQuit() && context.mounted) {
          _timer?.cancel();
          Navigator.of(context).pop();
        }
      },
      child: switch (_phase) {
        _Phase.intro => _intro(context),
        _Phase.running => _running(context),
        _Phase.results => _results(context, _result!),
      },
    );
  }

  Widget _intro(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final raw = ref.watch(labValuesProvider)[_historyKey];
    final history = raw is List ? raw.cast<Map>() : const <Map>[];
    return LabScaffold(
      title: 'Mock Interview',
      color: AppColors.rose,
      intro: '10 questions — 5 conceptual, 3 debugging traces and 2 architecture calls — with '
          '${MockConfig.secondsPerQuestion} seconds each. Unanswered questions count as wrong. '
          'You get a readiness score and the areas to study next.',
      children: [
        FilledButton.icon(
          onPressed: _start,
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Start mock interview'),
        ),
        if (history.isNotEmpty) ...[
          const LabSection('Recent attempts'),
          for (final h in history)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  leading: Text('${h['score']}', style: AppTypography.mono(size: 20, weight: FontWeight.w700)),
                  title: Text('${h['correct']}/${h['total']} correct', style: t.titleSmall),
                  subtitle: Text(
                    (h['weak'] as List).isEmpty ? 'No weak areas' : 'Weak: ${(h['weak'] as List).join(', ')}',
                    style: t.bodySmall,
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _running(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final q = _questions[_index];
    final picked = _answers[_index];
    final urgent = _left <= 15;
    return Scaffold(
      appBar: AppBar(
        title: Text('Question ${_index + 1} of ${_questions.length}'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                '0:${_left.toString().padLeft(2, '0')}',
                style: AppTypography.mono(size: 16, weight: FontWeight.w700, color: urgent ? AppColors.rose : null),
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(
            value: _left / MockConfig.secondsPerQuestion,
            minHeight: 4,
            color: urgent ? AppColors.rose : AppColors.indigo,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Wrap(spacing: 8, children: [
            Pill(q.kind.label, color: AppColors.rose),
            Pill(q.category.short, color: AppColors.indigo),
          ]),
          const SizedBox(height: 12),
          Text(q.prompt, style: t.titleMedium),
          const SizedBox(height: 16),
          for (final (i, o) in q.options.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: picked == i ? AppColors.indigo.withValues(alpha: 0.12) : Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: picked == i ? AppColors.indigo : Theme.of(context).colorScheme.outline),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => setState(() => _answers = [..._answers]..[_index] = i),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(picked == i ? Icons.radio_button_checked : Icons.radio_button_off,
                            size: 20, color: picked == i ? AppColors.indigo : context.forge.textMuted),
                        const SizedBox(width: 10),
                        Expanded(child: Text(o, style: t.bodyMedium)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _next,
            icon: Icon(_index == _questions.length - 1 ? Icons.flag : Icons.arrow_forward),
            label: Text(_index == _questions.length - 1
                ? 'Finish'
                : (picked == null ? 'Skip' : 'Next')),
          ),
        ],
      ),
    );
  }

  Widget _results(BuildContext context, MockResult r) {
    final t = Theme.of(context).textTheme;
    final color = r.readiness >= 85
        ? AppColors.emerald
        : r.readiness >= 50
            ? AppColors.amber
            : AppColors.rose;
    return LabScaffold(
      title: 'Your results',
      color: color,
      intro: 'Readiness weighs accuracy (95%) with a small bonus for pace (5%). '
          'Review every question below, then drill your weak areas.',
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                SizedBox(
                  width: 96,
                  height: 96,
                  child: Stack(fit: StackFit.expand, children: [
                    CircularProgressIndicator(value: r.readiness / 100, strokeWidth: 9, color: color),
                    Center(
                      child: Text('${r.readiness}', style: AppTypography.mono(size: 28, weight: FontWeight.w700)),
                    ),
                  ]),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.verdict, style: t.titleLarge?.copyWith(color: color)),
                      const SizedBox(height: 4),
                      Text('${r.correct}/${r.questions.length} correct · ${r.secondsUsed ~/ 60}m ${r.secondsUsed % 60}s',
                          style: t.bodyMedium),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const LabSection('By question type'),
        for (final e in r.byKind().entries) _Bar(label: e.key.label, value: e.value),
        const LabSection('By category'),
        for (final e in r.byCategory().entries) _Bar(label: e.key.label, value: e.value),
        if (r.weakAreas.isNotEmpty) ...[
          const SizedBox(height: 8),
          FeatureTile(
            icon: Icons.school_outlined,
            color: AppColors.amber,
            title: 'Study next: ${r.weakAreas.map((w) => w.short).join(', ')}',
            description: 'Drill these in the Q&A bank and flashcards, then retake the mock.',
            trailing: Wrap(spacing: 8, children: [
              OutlinedButton(onPressed: () => context.push(Routes.prep('qa')), child: const Text('Q&A bank')),
              OutlinedButton(onPressed: () => context.push(Routes.prep('flashcards')), child: const Text('Flashcards')),
            ]),
          ),
        ],
        const LabSection('Review'),
        for (final (i, q) in r.questions.indexed) _ReviewTile(index: i, question: q, picked: r.answers[i]),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _start,
          icon: const Icon(Icons.replay),
          label: const Text('Take another mock'),
        ),
      ],
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.label, required this.value});

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final color = value >= 0.8 ? AppColors.emerald : (value >= 0.6 ? AppColors.amber : AppColors.rose);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(label, style: t.labelLarge)),
            Text('${(value * 100).round()}%', style: AppTypography.mono(size: 12, weight: FontWeight.w700)),
          ]),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: value, minHeight: 6, color: color),
          ),
        ],
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.index, required this.question, required this.picked});

  final int index;
  final MockQuestion question;
  final int? picked;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ok = picked == question.answer;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          shape: const Border(),
          leading: Icon(ok ? Icons.check_circle : Icons.cancel, color: ok ? AppColors.emerald : AppColors.rose),
          title: Text('Q${index + 1} · ${question.kind.label}', style: t.titleSmall),
          subtitle: Text(question.prompt, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.bodySmall),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(question.prompt, style: t.bodyMedium),
            const SizedBox(height: 8),
            Text(
              picked == null ? 'Your answer: — (no answer)' : 'Your answer: ${question.options[picked!]}',
              style: t.bodyMedium?.copyWith(color: ok ? AppColors.emerald : AppColors.rose),
            ),
            if (!ok)
              Text('Correct: ${question.options[question.answer]}',
                  style: t.bodyMedium?.copyWith(color: AppColors.emerald)),
            const SizedBox(height: 8),
            Text(question.explanation, style: t.bodySmall),
          ],
        ),
      ),
    );
  }
}
