import 'dart:math' as math;

/// Chunkers and an offline BM25 retriever for the RAG Chunking lab.
///
/// Sizes are measured in words (≈ 1.33 tokens per English word) to keep the
/// lab dependency-free and explainable.
enum ChunkStrategy {
  fixed('Fixed-size', 'Every N words with overlap; ignores structure.'),
  recursive('Recursive', 'Paragraph → sentence → word, staying under the size.'),
  documentAware('Document-aware', 'Split by headings, prefix each chunk with its section path.');

  const ChunkStrategy(this.label, this.description);
  final String label;
  final String description;
}

class Chunk {
  const Chunk({required this.index, required this.text, required this.overlapWords, this.section});

  final int index;
  final String text;

  /// Words at the start of this chunk repeated from the previous chunk.
  final int overlapWords;
  final String? section;

  int get words => _words(text).length;
  int get approxTokens => (words * 1.33).round();
}

List<String> _words(String s) => s.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

final _sentenceEnd = RegExp(r'(?<=[.!?])\s+');

/// Splits [doc] into chunks of at most [size] words with [overlap] words
/// carried over from the previous chunk.
List<Chunk> chunkDocument(String doc, ChunkStrategy strategy, {required int size, required int overlap}) {
  assert(size > 0 && overlap >= 0);
  final ov = math.min(overlap, size ~/ 2); // overlap ≥ size would never advance
  switch (strategy) {
    case ChunkStrategy.fixed:
      return _fixed(_words(_stripMarkdown(doc)), size, ov);
    case ChunkStrategy.recursive:
      return _recursive(_paragraphs(_stripMarkdown(doc)), size, ov);
    case ChunkStrategy.documentAware:
      final out = <Chunk>[];
      for (final section in _sections(doc)) {
        final header = section.path.isEmpty ? '' : '${section.path}\n';
        for (final c in _recursive(_paragraphs(section.body), size, ov)) {
          out.add(Chunk(
            index: out.length,
            text: '$header${c.text}',
            overlapWords: c.overlapWords,
            section: section.path,
          ));
        }
      }
      return out;
  }
}

List<Chunk> _fixed(List<String> words, int size, int overlap) {
  final out = <Chunk>[];
  var start = 0;
  while (start < words.length) {
    final end = math.min(start + size, words.length);
    out.add(Chunk(
      index: out.length,
      text: words.sublist(start, end).join(' '),
      overlapWords: out.isEmpty ? 0 : overlap,
    ));
    if (end == words.length) break;
    start = end - overlap;
  }
  return out;
}

/// Greedy merge of units (paragraphs, then sentences, then words) up to size.
List<Chunk> _recursive(List<String> paragraphs, int size, int overlap) {
  final units = <String>[];
  for (final p in paragraphs) {
    if (_words(p).length <= size) {
      units.add(p);
      continue;
    }
    for (final s in p.split(_sentenceEnd)) {
      final w = _words(s);
      if (w.length <= size) {
        units.add(s);
      } else {
        for (var i = 0; i < w.length; i += size) {
          units.add(w.sublist(i, math.min(i + size, w.length)).join(' '));
        }
      }
    }
  }

  final out = <Chunk>[];
  var current = <String>[];
  var carried = 0;
  void flush() {
    if (current.isEmpty) return;
    out.add(Chunk(index: out.length, text: current.join(' '), overlapWords: carried));
    final tail = overlap == 0 ? <String>[] : _words(current.join(' '));
    final keep = tail.length <= overlap ? tail : tail.sublist(tail.length - overlap);
    current = keep.isEmpty ? [] : [keep.join(' ')];
    carried = keep.length;
  }

  for (final u in units) {
    final next = _words([...current, u].join(' ')).length;
    if (next > size && _words(current.join(' ')).length > carried) flush();
    current.add(u);
  }
  if (_words(current.join(' ')).length > carried) flush();
  return out;
}

List<String> _paragraphs(String text) => text
    .split(RegExp(r'\n\s*\n'))
    .map((p) => p.replaceAll(RegExp(r'\s+'), ' ').trim())
    .where((p) => p.isNotEmpty)
    .toList();

String _stripMarkdown(String s) => s
    .replaceAll(RegExp(r'^#+\s*', multiLine: true), '')
    .replaceAll('**', '');

class _Section {
  const _Section(this.path, this.body);
  final String path;
  final String body;
}

List<_Section> _sections(String doc) {
  final out = <_Section>[];
  String? title;
  String? heading;
  final body = StringBuffer();
  void flush() {
    final text = body.toString().replaceAll('**', '').trim();
    if (text.isNotEmpty) {
      out.add(_Section([?title, ?heading].join(' > '), text));
    }
    body.clear();
  }

  for (final line in doc.split('\n')) {
    final m = RegExp(r'^(#{1,3})\s+(.*)$').firstMatch(line);
    if (m != null) {
      flush();
      if (m.group(1)!.length == 1) {
        title = m.group(2)!.trim();
        heading = null;
      } else {
        heading = m.group(2)!.trim();
      }
    } else {
      body.writeln(line);
    }
  }
  flush();
  return out;
}

// ---------------------------------------------------------------------------
// BM25 retrieval
// ---------------------------------------------------------------------------

const _stop = {
  'a', 'an', 'the', 'and', 'or', 'of', 'to', 'in', 'on', 'for', 'is', 'are', 'do', 'does',
  'i', 'my', 'me', 'how', 'what', 'when', 'which', 'can', 'it', 'if', 'be', 'with', 'get',
  'should', 'will', 'there', 'happens', 'much', 'many', 'am', 'that', 'this', 'by', 'at',
};

List<String> tokenize(String s) => s
    .toLowerCase()
    .split(RegExp(r'[^a-z0-9]+'))
    .where((t) => t.isNotEmpty && !_stop.contains(t))
    .map((t) => t.length > 4 && t.endsWith('s') ? t.substring(0, t.length - 1) : t)
    .toList();

class ScoredChunk {
  const ScoredChunk(this.chunk, this.score);
  final Chunk chunk;
  final double score;
}

/// Okapi BM25 over the chunk set (k1 = 1.5, b = 0.75).
List<ScoredChunk> bm25(String query, List<Chunk> chunks, {int k = 3, double k1 = 1.5, double b = 0.75}) {
  if (chunks.isEmpty) return const [];
  final docs = [for (final c in chunks) tokenize(c.text)];
  final avgLen = docs.fold<int>(0, (s, d) => s + d.length) / docs.length;
  final df = <String, int>{};
  for (final d in docs) {
    for (final t in d.toSet()) {
      df[t] = (df[t] ?? 0) + 1;
    }
  }
  final n = docs.length;
  final q = tokenize(query).toSet();
  final scored = <ScoredChunk>[];
  for (final (i, d) in docs.indexed) {
    final tf = <String, int>{};
    for (final t in d) {
      tf[t] = (tf[t] ?? 0) + 1;
    }
    var score = 0.0;
    for (final t in q) {
      final f = tf[t];
      if (f == null) continue;
      final idf = math.log(1 + (n - df[t]! + 0.5) / (df[t]! + 0.5));
      score += idf * (f * (k1 + 1)) / (f + k1 * (1 - b + b * d.length / avgLen));
    }
    scored.add(ScoredChunk(chunks[i], score));
  }
  scored.sort((x, y) => y.score.compareTo(x.score));
  return scored.where((s) => s.score > 0).take(k).toList();
}

// ---------------------------------------------------------------------------
// Evaluation
// ---------------------------------------------------------------------------

enum HitKind { complete, partial, miss }

String _norm(String s) => s.toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// complete: one retrieved chunk contains every evidence phrase;
/// partial: the evidence is spread over retrieved chunks or only some found.
HitKind judge(List<ScoredChunk> retrieved, List<String> evidence) {
  final texts = retrieved.map((r) => _norm(r.chunk.text)).toList();
  final ev = evidence.map(_norm).toList();
  if (texts.any((t) => ev.every(t.contains))) return HitKind.complete;
  if (ev.any((e) => texts.any((t) => t.contains(e)))) return HitKind.partial;
  return HitKind.miss;
}

class RetrievalReport {
  const RetrievalReport({
    required this.chunks,
    required this.complete,
    required this.partial,
    required this.queries,
    required this.avgContextTokens,
  });

  final int chunks;
  final int complete;
  final int partial;
  final int queries;

  /// Mean tokens sent to the model per query (sum of the top-k chunks).
  final double avgContextTokens;

  double get completeRate => queries == 0 ? 0 : complete / queries;
}

RetrievalReport evaluate(List<Chunk> chunks, List<({String q, List<String> evidence})> queries, {int k = 3}) {
  var complete = 0, partial = 0;
  var tokens = 0;
  for (final query in queries) {
    final top = bm25(query.q, chunks, k: k);
    tokens += top.fold<int>(0, (s, r) => s + r.chunk.approxTokens);
    switch (judge(top, query.evidence)) {
      case HitKind.complete:
        complete++;
      case HitKind.partial:
        partial++;
      case HitKind.miss:
        break;
    }
  }
  return RetrievalReport(
    chunks: chunks.length,
    complete: complete,
    partial: partial,
    queries: queries.length,
    avgContextTokens: queries.isEmpty ? 0 : tokens / queries.length,
  );
}
