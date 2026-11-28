import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/state/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/widgets.dart';
import '../lab_catalog.dart';
import '../widgets/lab_widgets.dart';
import 'chunking.dart';
import 'rag_docs.dart';

/// Retrieval settings persisted under `rag.settings`.
class RagSettings {
  const RagSettings({
    this.docId = 'policy',
    this.strategy = ChunkStrategy.fixed,
    this.size = 40,
    this.overlapPct = 0,
  });

  final String docId;
  final ChunkStrategy strategy;
  final int size;
  final int overlapPct;

  int get overlapWords => (size * overlapPct / 100).round();

  RagSettings copyWith({String? docId, ChunkStrategy? strategy, int? size, int? overlapPct}) => RagSettings(
        docId: docId ?? this.docId,
        strategy: strategy ?? this.strategy,
        size: size ?? this.size,
        overlapPct: overlapPct ?? this.overlapPct,
      );

  Map<String, Object?> toJson() => {'doc': docId, 's': strategy.name, 'size': size, 'ov': overlapPct};

  factory RagSettings.fromJson(Object? j) {
    if (j is! Map) return const RagSettings();
    return RagSettings(
      docId: j['doc'] as String? ?? 'policy',
      strategy: ChunkStrategy.values.firstWhere((s) => s.name == j['s'], orElse: () => ChunkStrategy.fixed),
      size: (j['size'] as num?)?.toInt() ?? 40,
      overlapPct: (j['ov'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Challenge: every query fully supported within this context budget.
const ragTokenBudget = 600;

class RagScreen extends ConsumerWidget {
  const RagScreen({super.key});

  static const _key = 'rag.settings';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = RagSettings.fromJson(ref.watch(labValuesProvider)[_key]);
    final doc = ragDocs.firstWhere((d) => d.id == s.docId, orElse: () => ragDocs.first);
    final chunks = chunkDocument(doc.text, s.strategy, size: s.size, overlap: s.overlapWords);
    final report = evaluate(chunks, doc.queries);
    final solved = report.complete == report.queries && report.avgContextTokens <= ragTokenBudget;
    final awarded = ref.watch(progressProvider.select((p) => p.awarded.contains(LabXp.ragKey(doc.id))));
    final t = Theme.of(context).textTheme;

    void set(RagSettings next) {
      ref.read(labValuesProvider.notifier).set(_key, next.toJson());
      final nextDoc = ragDocs.firstWhere((d) => d.id == next.docId);
      final r = evaluate(
        chunkDocument(nextDoc.text, next.strategy, size: next.size, overlap: next.overlapWords),
        nextDoc.queries,
      );
      final notifier = ref.read(progressProvider.notifier);
      if (r.complete == r.queries && r.avgContextTokens <= ragTokenBudget) {
        final gained = notifier.awardOnce(LabXp.ragKey(nextDoc.id), LabXp.rag);
        if (gained > 0) showXpSnack(context, 'Retrieval challenge cleared', gained);
      } else {
        notifier.registerActivity();
      }
    }

    return LabScaffold(
      title: 'RAG Chunking Lab',
      color: Lab.rag.color,
      intro: 'Chunks are retrieved with BM25 (top 3). A query is fully supported when one retrieved chunk '
          'contains all of its evidence. Challenge: support every query while sending at most '
          '$ragTokenBudget context tokens per query on average.',
      children: [
        const LabSection('Document'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final d in ragDocs)
              ChoiceChip(
                label: Text(d.title),
                selected: d.id == doc.id,
                onSelected: (_) => set(s.copyWith(docId: d.id)),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(doc.kind, style: t.bodySmall),
        const LabSection('Strategy'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final st in ChunkStrategy.values)
              ChoiceChip(
                label: Text(st.label),
                selected: st == s.strategy,
                onSelected: (_) => set(s.copyWith(strategy: st)),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(s.strategy.description, style: t.bodySmall),
        const SizedBox(height: 8),
        LabeledSlider(
          label: 'Chunk size',
          valueLabel: '${s.size} words ≈ ${(s.size * 1.33).round()} tok',
          value: s.size.toDouble(),
          min: 10,
          max: 400,
          divisions: 39,
          onChanged: (v) => set(s.copyWith(size: v.round())),
        ),
        LabeledSlider(
          label: 'Overlap',
          valueLabel: '${s.overlapPct}% · ${s.overlapWords} words',
          value: s.overlapPct.toDouble(),
          min: 0,
          max: 50,
          divisions: 10,
          onChanged: (v) => set(s.copyWith(overlapPct: v.round())),
        ),
        const SizedBox(height: 4),
        _ReportCard(report: report, solved: solved, awarded: awarded),
        LabSection('Chunks (${chunks.length})'),
        _ChunkMap(chunks: chunks, size: s.size),
        const LabSection('Queries · tap to inspect retrieval'),
        for (final q in doc.queries) _QueryTile(query: q, chunks: chunks),
      ],
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({required this.report, required this.solved, required this.awarded});

  final RetrievalReport report;
  final bool solved;
  final bool awarded;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final over = report.avgContextTokens > ragTokenBudget;
    Widget metric(String label, String value, Color? color) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(value, style: AppTypography.mono(size: 18, weight: FontWeight.w700, color: color)),
              ),
              Text(label, style: t.bodySmall),
            ],
          ),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              metric('fully supported', '${report.complete}/${report.queries}',
                  report.complete == report.queries ? AppColors.emerald : AppColors.rose),
              metric('partial', '${report.partial}', AppColors.amber),
              metric('ctx tok / query', report.avgContextTokens.round().toString(),
                  over ? AppColors.rose : AppColors.emerald),
            ]),
            const SizedBox(height: 12),
            if (solved)
              SuccessBanner(
                title: awarded ? 'Challenge cleared' : 'Challenge met',
                body: 'Every answer is fully supported within the $ragTokenBudget-token budget.',
              )
            else
              Text(
                report.complete < report.queries
                    ? 'Some evidence is split across chunks or not retrieved. Try larger chunks, overlap or a structure-aware strategy.'
                    : 'All answers supported, but you send ${report.avgContextTokens.round()} tokens per query. Can smaller, smarter chunks do it for less?',
                style: t.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}

class _ChunkMap extends StatelessWidget {
  const _ChunkMap({required this.chunks, required this.size});

  final List<Chunk> chunks;
  final int size;

  @override
  Widget build(BuildContext context) {
    final palette = [AppColors.sky, AppColors.indigo, AppColors.emerald, AppColors.amber];
    final shown = chunks.take(60).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (final c in shown)
              Tooltip(
                message: '#${c.index + 1} · ${c.words} words${c.overlapWords > 0 ? ' · ${c.overlapWords} overlap' : ''}',
                child: InkWell(
                  onTap: () => showModalBottomSheet<void>(
                    context: context,
                    showDragHandle: true,
                    isScrollControlled: true,
                    builder: (_) => _ChunkSheet(chunk: c),
                  ),
                  child: Container(
                    height: 22,
                    width: (8 + 70 * c.words / (size < 40 ? 40 : size)).clamp(10, 80).toDouble(),
                    decoration: BoxDecoration(
                      color: palette[c.index % palette.length].withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(5),
                      border: c.overlapWords > 0
                          ? const Border(left: BorderSide(color: AppColors.rose, width: 3))
                          : null,
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '${chunks.length > 60 ? 'First 60 of ${chunks.length} chunks. ' : ''}Width = length; red edge = overlap. Tap a chunk to read it.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _ChunkSheet extends StatelessWidget {
  const _ChunkSheet({required this.chunk});

  final Chunk chunk;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Chunk #${chunk.index + 1}', style: t.titleMedium),
            Text('${chunk.words} words ≈ ${chunk.approxTokens} tokens · ${chunk.overlapWords} overlap words',
                style: t.bodySmall),
            const SizedBox(height: 12),
            Flexible(child: SingleChildScrollView(child: Text(chunk.text, style: t.bodyMedium))),
          ],
        ),
      ),
    );
  }
}

class _QueryTile extends StatelessWidget {
  const _QueryTile({required this.query, required this.chunks});

  final ({String q, List<String> evidence}) query;
  final List<Chunk> chunks;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final top = bm25(query.q, chunks);
    final verdict = judge(top, query.evidence);
    final (icon, color, label) = switch (verdict) {
      HitKind.complete => (Icons.check_circle, AppColors.emerald, 'Fully supported'),
      HitKind.partial => (Icons.timelapse, AppColors.amber, 'Evidence split or incomplete'),
      HitKind.miss => (Icons.cancel, AppColors.rose, 'Evidence not retrieved'),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          shape: const Border(),
          leading: Icon(icon, color: color),
          title: Text(query.q, style: t.titleSmall),
          subtitle: Text(label, style: t.bodySmall?.copyWith(color: color)),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Evidence needed: ${query.evidence.map((e) => '"$e"').join(' + ')}', style: t.bodySmall),
            const SizedBox(height: 10),
            if (top.isEmpty) Text('No chunk matched any query term.', style: t.bodyMedium),
            for (final (rank, r) in top.indexed) ...[
              Row(children: [
                Pill('#${rank + 1} · chunk ${r.chunk.index + 1}', color: AppColors.sky),
                const SizedBox(width: 8),
                Text('BM25 ${r.score.toStringAsFixed(2)}', style: AppTypography.mono(size: 11)),
              ]),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: context.forge.surfaceHigh,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text.rich(highlightEvidence(r.chunk.text, query.evidence, t.bodySmall!)),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

/// Bold + tinted spans for every evidence phrase found in [text].
TextSpan highlightEvidence(String text, List<String> evidence, TextStyle base) {
  final lower = text.toLowerCase();
  final marks = <(int, int)>[];
  for (final e in evidence) {
    final needle = e.toLowerCase();
    var i = lower.indexOf(needle);
    while (i >= 0) {
      marks.add((i, i + needle.length));
      i = lower.indexOf(needle, i + needle.length);
    }
  }
  marks.sort((a, b) => a.$1.compareTo(b.$1));
  final spans = <TextSpan>[];
  var pos = 0;
  for (final (s, e) in marks) {
    if (s < pos) continue; // overlapping marks
    if (s > pos) spans.add(TextSpan(text: text.substring(pos, s)));
    spans.add(TextSpan(
      text: text.substring(s, e),
      style: TextStyle(fontWeight: FontWeight.w700, backgroundColor: AppColors.emerald.withValues(alpha: 0.25)),
    ));
    pos = e;
  }
  if (pos < text.length) spans.add(TextSpan(text: text.substring(pos)));
  return TextSpan(style: base, children: spans);
}
