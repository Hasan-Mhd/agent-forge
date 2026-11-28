import '../../data/curriculum/curriculum.dart';
import '../interview/data/qa_bank.dart';
import '../interview/data/system_design.dart';
import '../labs/bughunt/traces.dart';
import '../labs/debugger/challenges.dart';
import '../labs/lab_catalog.dart';
import '../projects/data/projects.dart';
import '../resources/resources_data.dart';

enum SearchKind {
  lesson('Lesson'),
  lab('Lab'),
  project('Project'),
  question('Interview Q&A'),
  design('System design'),
  resource('Resource');

  const SearchKind(this.label);
  final String label;
}

class SearchEntry {
  const SearchEntry({
    required this.kind,
    required this.id,
    required this.title,
    required this.subtitle,
    required this.body,
  });

  final SearchKind kind;

  /// Lesson / lab / project / question / design-case / resource id.
  final String id;
  final String title;
  final String subtitle;
  final String body;
}

class SearchHit {
  const SearchHit(this.entry, this.score);

  final SearchEntry entry;
  final int score;
}

/// Everything searchable in the app, built once from the static content.
final List<SearchEntry> searchIndex = [
  for (final m in Curriculum.modules)
    for (final l in m.lessons)
      SearchEntry(
        kind: SearchKind.lesson,
        id: l.id,
        title: l.title,
        subtitle: 'Module ${m.number} · ${m.title}',
        body: [l.summary, l.concept, ...l.takeaways, ...l.pitfalls, l.flow.title].join(' '),
      ),
  for (final lab in Lab.values)
    SearchEntry(kind: SearchKind.lab, id: lab.id, title: lab.title, subtitle: 'Lab', body: lab.description),
  for (final c in debugChallenges)
    SearchEntry(
      kind: SearchKind.lab,
      id: Lab.debugger.id,
      title: 'Debugger: ${c.title}',
      subtitle: 'Prompt & JSON Schema Debugger',
      body: '${c.scenario} ${c.hint}',
    ),
  for (final b in bugTraces)
    SearchEntry(
      kind: SearchKind.lab,
      id: Lab.bugHunt.id,
      title: 'Bug Hunt: ${b.title}',
      subtitle: 'Bug Hunt · agent failure modes',
      body: b.setup,
    ),
  for (final p in portfolioProjects)
    SearchEntry(
      kind: SearchKind.project,
      id: p.id,
      title: p.title,
      subtitle: 'Project ${p.number} · ${p.stack.take(3).join(', ')}',
      body: [p.tagline, p.problem, p.roi, ...p.stack, ...p.features].join(' '),
    ),
  for (final q in qaBank)
    SearchEntry(
      kind: SearchKind.question,
      id: q.id,
      title: q.question,
      subtitle: '${q.category.short} · ${q.difficulty.label}',
      body: '${q.answer} ${q.deepDive}',
    ),
  for (final d in designCases)
    SearchEntry(
      kind: SearchKind.design,
      id: d.id,
      title: d.title,
      subtitle: 'System design case',
      body: [d.prompt, ...d.functional, ...d.nonFunctional, ...d.components.map((c) => '${c.$1} ${c.$2}')].join(' '),
    ),
  for (final r in learningResources)
    SearchEntry(
      kind: SearchKind.resource,
      id: r.id,
      title: r.title,
      subtitle: '${r.platform.label} · ${r.provider}',
      body: r.description,
    ),
];

List<String> _terms(String query) =>
    query.toLowerCase().split(RegExp(r'\s+')).where((t) => t.length > 1).toList();

int _count(String hay, String needle) {
  var n = 0, i = hay.indexOf(needle);
  while (i >= 0 && n < 3) {
    n++;
    i = hay.indexOf(needle, i + needle.length);
  }
  return n;
}

/// Ranked search: every term must appear (AND); title matches weigh most.
List<SearchHit> search(String query, {Iterable<SearchEntry>? index, int limit = 60}) {
  final terms = _terms(query);
  if (terms.isEmpty) return const [];
  final phrase = query.trim().toLowerCase();
  final hits = <SearchHit>[];
  for (final e in index ?? searchIndex) {
    final title = e.title.toLowerCase();
    final sub = e.subtitle.toLowerCase();
    final body = e.body.toLowerCase();
    var score = 0;
    var all = true;
    for (final t in terms) {
      final inTitle = title.contains(t);
      final inSub = sub.contains(t);
      final inBody = body.contains(t);
      if (!inTitle && !inSub && !inBody) {
        all = false;
        break;
      }
      if (inTitle) score += 10 + (RegExp('\\b${RegExp.escape(t)}').hasMatch(title) ? 3 : 0);
      if (inSub) score += 4;
      score += _count(body, t);
    }
    if (!all) continue;
    if (terms.length > 1 && title.contains(phrase)) score += 15;
    hits.add(SearchHit(e, score));
  }
  hits.sort((a, b) => b.score.compareTo(a.score));
  return hits.take(limit).toList();
}
