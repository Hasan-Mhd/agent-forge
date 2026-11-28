import 'data/projects.dart';

/// Repo-friendly slug, e.g. "Custom Multi-Tool MCP Server Suite" → "custom-multi-tool-mcp-server-suite".
String projectSlug(PortfolioProject p) => p.title
    .toLowerCase()
    .replaceAll('&', 'and')
    .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
    .replaceAll(RegExp(r'^-|-$'), '');

/// Repository directory name from a GitHub URL, or the project slug.
String repoDirName(PortfolioProject p, String repoUrl) {
  final m = RegExp(r'github\.com/[^/\s]+/([^/\s#?]+?)(?:\.git)?/?$').firstMatch(repoUrl.trim());
  return m?.group(1) ?? projectSlug(p);
}

String _mermaidLabel(String s) => s.replaceAll('"', "'").replaceAll('\n', ' ');

/// Mermaid flowchart of the architecture layers (GitHub renders it natively).
String mermaidDiagram(PortfolioProject p) {
  final b = StringBuffer('flowchart TD\n');
  final ids = <List<String>>[];
  for (final (li, layer) in p.architecture.indexed) {
    final row = <String>[];
    for (final (ni, node) in layer.nodes.indexed) {
      final id = 'n${li}_$ni';
      row.add(id);
      final detail = node.detail == null ? '' : '<br/><small>${_mermaidLabel(node.detail!)}</small>';
      b.writeln('  $id["${_mermaidLabel(node.title)}$detail"]');
    }
    ids.add(row);
  }
  for (var li = 1; li < ids.length; li++) {
    final label = p.architecture[li].edge;
    for (final from in ids[li - 1]) {
      for (final to in ids[li]) {
        b.writeln(label == null ? '  $from --> $to' : '  $from -->|${_mermaidLabel(label)}| $to');
      }
    }
  }
  return b.toString().trimRight();
}

/// Professional README for a portfolio project. [repoUrl] is optional; when
/// given, the clone command uses it. [done] milestone ids render as checked
/// roadmap items.
String generateReadme(PortfolioProject p, {String repoUrl = '', Set<String> done = const {}}) {
  final url = repoUrl.trim();
  final dir = repoDirName(p, url);
  final b = StringBuffer()
    ..writeln('# ${p.title}')
    ..writeln()
    ..writeln('> ${p.tagline}')
    ..writeln()
    ..writeln(p.stack.map((s) => '`$s`').join(' · '))
    ..writeln()
    ..writeln('## Why this exists')
    ..writeln()
    ..writeln(p.roi)
    ..writeln()
    ..writeln('## What it does')
    ..writeln()
    ..writeln(p.problem)
    ..writeln()
    ..writeln('## Features')
    ..writeln();
  for (final f in p.features) {
    b.writeln('- $f');
  }
  b
    ..writeln()
    ..writeln('## Architecture')
    ..writeln()
    ..writeln('```mermaid')
    ..writeln(mermaidDiagram(p))
    ..writeln('```')
    ..writeln()
    ..writeln('## Project structure')
    ..writeln()
    ..writeln('```text')
    ..writeln(p.folderTree.trim())
    ..writeln('```')
    ..writeln()
    ..writeln('## Getting started')
    ..writeln()
    ..writeln('```bash');
  if (url.isNotEmpty) b.writeln('git clone $url');
  b.writeln('cd $dir');
  for (final step in p.setup) {
    final isCommand = !RegExp(r'^[A-Z][a-z]+ ').hasMatch(step);
    b.writeln(isCommand ? step : '# $step');
  }
  b
    ..writeln('```')
    ..writeln()
    ..writeln('### Configuration')
    ..writeln()
    ..writeln('| Variable | Purpose |')
    ..writeln('|---|---|');
  p.envVars.forEach((k, v) => b.writeln('| `$k` | $v |'));
  b
    ..writeln()
    ..writeln('Secrets are read from the environment only and never committed. See `.env.example`.')
    ..writeln()
    ..writeln('## Evaluation')
    ..writeln()
    ..writeln('Quality is measured, not assumed. The eval suite runs in CI on every change.')
    ..writeln()
    ..writeln('| Metric | Target | How it is measured |')
    ..writeln('|---|---|---|');
  for (final m in p.metrics) {
    b.writeln('| ${m.name} | ${m.target} | ${m.how} |');
  }
  b
    ..writeln()
    ..writeln('## Roadmap')
    ..writeln();
  for (final m in p.milestones) {
    b.writeln('- [${done.contains(m.id) ? 'x' : ' '}] ${m.title}');
  }
  b
    ..writeln()
    ..writeln('## License')
    ..writeln()
    ..writeln('MIT');
  return b.toString();
}
