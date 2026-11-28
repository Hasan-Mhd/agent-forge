import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/widgets.dart';
import '../interview/data/qa_bank.dart';
import '../interview/qa_bank_screen.dart';
import '../resources/resources_data.dart';
import '../resources/resources_screen.dart';
import 'search_index.dart';

(IconData, Color) kindStyle(SearchKind k) => switch (k) {
      SearchKind.lesson => (Icons.menu_book_outlined, AppColors.indigo),
      SearchKind.lab => (Icons.science_outlined, AppColors.emerald),
      SearchKind.project => (Icons.rocket_launch_outlined, AppColors.amber),
      SearchKind.question => (Icons.quiz_outlined, AppColors.sky),
      SearchKind.design => (Icons.architecture, const Color(0xFF14B8A6)),
      SearchKind.resource => (Icons.local_library_outlined, AppColors.rose),
    };

/// Search across lessons, labs, projects, interview content and resources.
class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  String _query = '';
  SearchKind? _kind;

  void _open(SearchEntry e) {
    switch (e.kind) {
      case SearchKind.lesson:
        context.push(Routes.lesson(e.id));
      case SearchKind.lab:
        context.push(Routes.lab(e.id));
      case SearchKind.project:
        context.go(Routes.project(e.id));
      case SearchKind.design:
        context.push(Routes.designCase(e.id));
      case SearchKind.question:
        final q = questionById(e.id)!;
        showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.75,
            maxChildSize: 0.95,
            builder: (_, controller) => ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [QaCard(question: q)],
            ),
          ),
        );
      case SearchKind.resource:
        openResource(context, learningResources.firstWhere((r) => r.id == e.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final hits = search(_query, limit: 200);
    final counts = <SearchKind, int>{};
    for (final h in hits) {
      counts[h.entry.kind] = (counts[h.entry.kind] ?? 0) + 1;
    }
    final shown = hits.where((h) => _kind == null || h.entry.kind == _kind).take(60).toList();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: TextField(
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'Search lessons, labs, projects, Q&A…',
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (_query.trim().length < 2) ...[
            const SizedBox(height: 24),
            FeatureTile(
              icon: Icons.manage_search,
              color: AppColors.indigo,
              title: 'Search everything',
              description: 'Try "MCP", "chunking", "idempotency", "LangGraph interrupt" or "prompt injection". '
                  'Results cover ${searchIndex.length} lessons, labs, projects, interview questions, '
                  'design cases and resources — all offline.',
            ),
          ] else ...[
            Wrap(spacing: 8, runSpacing: 8, children: [
              ChoiceChip(
                label: Text('All (${hits.length})'),
                selected: _kind == null,
                onSelected: (_) => setState(() => _kind = null),
              ),
              for (final k in SearchKind.values)
                if ((counts[k] ?? 0) > 0)
                  ChoiceChip(
                    label: Text('${k.label} (${counts[k]})'),
                    selected: _kind == k,
                    onSelected: (_) => setState(() => _kind = _kind == k ? null : k),
                  ),
            ]),
            const SizedBox(height: 12),
            if (hits.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text('No results for "$_query". Try fewer or different words.', style: t.bodyMedium),
              ),
            for (final h in shown)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    leading: Icon(kindStyle(h.entry.kind).$1, color: kindStyle(h.entry.kind).$2),
                    title: Text(h.entry.title, style: t.titleSmall),
                    subtitle: Text(h.entry.subtitle, style: t.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                    trailing: Pill(h.entry.kind.label, color: kindStyle(h.entry.kind).$2),
                    onTap: () => _open(h.entry),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
