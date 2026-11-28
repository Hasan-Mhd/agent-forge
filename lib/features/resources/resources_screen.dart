import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/state/providers.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../data/curriculum/curriculum.dart';
import '../../data/curriculum/models.dart';
import 'resources_data.dart';

/// Pure filter used by the screen (and tests).
List<LearningResource> filterResources({
  String query = '',
  Set<ResourcePlatform> platforms = const {},
  ResourceCost? cost,
  Level? level,
  bool queueOnly = false,
  Set<String> bookmarks = const {},
}) {
  final q = query.trim().toLowerCase();
  return learningResources.where((r) {
    if (platforms.isNotEmpty && !platforms.contains(r.platform)) return false;
    if (cost != null && r.cost != cost) return false;
    if (level != null && r.level != level) return false;
    if (queueOnly && !bookmarks.contains(r.bookmarkId)) return false;
    if (q.isEmpty) return true;
    return '${r.title} ${r.provider} ${r.description}'.toLowerCase().contains(q);
  }).toList();
}

Color platformColor(ResourcePlatform p) => switch (p) {
      ResourcePlatform.deeplearningAi => AppColors.indigo,
      ResourcePlatform.coursera => AppColors.sky,
      ResourcePlatform.youtube => AppColors.rose,
      ResourcePlatform.udemy => const Color(0xFF8B5CF6),
      ResourcePlatform.docs => AppColors.emerald,
      ResourcePlatform.article => AppColors.amber,
    };

IconData platformIcon(ResourcePlatform p) => switch (p) {
      ResourcePlatform.deeplearningAi => Icons.school_outlined,
      ResourcePlatform.coursera => Icons.cast_for_education,
      ResourcePlatform.youtube => Icons.smart_display_outlined,
      ResourcePlatform.udemy => Icons.shopping_bag_outlined,
      ResourcePlatform.docs => Icons.description_outlined,
      ResourcePlatform.article => Icons.article_outlined,
    };

Future<void> openResource(BuildContext context, LearningResource r) async {
  final ok = await launchUrl(Uri.parse(r.url), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not open ${r.url}')),
    );
  }
}

/// Resources tab: searchable, filterable library with a study queue.
class ResourcesScreen extends ConsumerStatefulWidget {
  const ResourcesScreen({super.key});

  @override
  ConsumerState<ResourcesScreen> createState() => _ResourcesScreenState();
}

class _ResourcesScreenState extends ConsumerState<ResourcesScreen> {
  String _query = '';
  final Set<ResourcePlatform> _platforms = {};
  ResourceCost? _cost;
  Level? _level;
  bool _queueOnly = false;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final bookmarks = ref.watch(bookmarksProvider);
    final queued = learningResources.where((r) => bookmarks.contains(r.bookmarkId)).length;
    final items = filterResources(
      query: _query,
      platforms: _platforms,
      cost: _cost,
      level: _level,
      queueOnly: _queueOnly,
      bookmarks: bookmarks,
    );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            const TabHeader(title: 'Resources', subtitle: 'Curated courses, channels and docs'),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Search courses, channels, docs',
                    ),
                    onChanged: (v) => setState(() => _query = v),
                  ),
                  const SizedBox(height: 12),
                  FilterChip(
                    avatar: Icon(_queueOnly ? Icons.bookmark : Icons.bookmark_border, size: 18),
                    label: Text('My study queue ($queued)'),
                    selected: _queueOnly,
                    showCheckmark: false,
                    onSelected: (v) => setState(() => _queueOnly = v),
                  ),
                  const SizedBox(height: 12),
                  Text('PLATFORM', style: t.labelSmall?.copyWith(letterSpacing: 1.1)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final p in ResourcePlatform.values)
                      FilterChip(
                        label: Text(p.label),
                        selected: _platforms.contains(p),
                        onSelected: (v) => setState(() => v ? _platforms.add(p) : _platforms.remove(p)),
                      ),
                  ]),
                  const SizedBox(height: 12),
                  Text('COST & LEVEL', style: t.labelSmall?.copyWith(letterSpacing: 1.1)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final c in ResourceCost.values)
                      ChoiceChip(
                        label: Text(c.label),
                        selected: _cost == c,
                        onSelected: (_) => setState(() => _cost = _cost == c ? null : c),
                      ),
                    for (final l in Level.values)
                      ChoiceChip(
                        label: Text(l.label),
                        selected: _level == l,
                        onSelected: (_) => setState(() => _level = _level == l ? null : l),
                      ),
                  ]),
                  const SizedBox(height: 14),
                  Text('${items.length} resources', style: t.labelMedium),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  _queueOnly && queued == 0
                      ? 'Your study queue is empty. Tap the bookmark on any resource to add it.'
                      : 'No resources match these filters.',
                  style: t.bodyMedium,
                ),
              ),
            for (final r in items)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: ResourceCard(resource: r, queued: bookmarks.contains(r.bookmarkId)),
              ),
          ],
        ),
      ),
    );
  }
}

class ResourceCard extends ConsumerWidget {
  const ResourceCard({super.key, required this.resource, required this.queued});

  final LearningResource resource;
  final bool queued;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final r = resource;
    final color = platformColor(r.platform);
    final module = Curriculum.modules[r.module - 1];
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => openResource(context, r),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 6, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(platformIcon(r.platform), color: color, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.title, style: t.titleSmall),
                    const SizedBox(height: 2),
                    Text(r.provider, style: t.labelSmall),
                    const SizedBox(height: 6),
                    Text(r.description, style: t.bodySmall),
                    if (r.note != null) ...[
                      const SizedBox(height: 4),
                      Text(r.note!, style: t.bodySmall?.copyWith(color: AppColors.amber)),
                    ],
                    const SizedBox(height: 8),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      Pill(r.platform.label, color: color),
                      Pill(r.cost.label, color: r.cost == ResourceCost.free ? AppColors.emerald : AppColors.amber),
                      Pill(r.level.label, color: context.forge.textMuted),
                      Pill('M${module.number} · ${module.axis.shortLabel}', color: AppColors.moduleAccent(module.number)),
                    ]),
                  ],
                ),
              ),
              Column(
                children: [
                  IconButton(
                    tooltip: queued ? 'Remove from study queue' : 'Save to my study queue',
                    onPressed: () => ref.read(bookmarksProvider.notifier).toggle(r.bookmarkId),
                    icon: Icon(queued ? Icons.bookmark : Icons.bookmark_border,
                        color: queued ? AppColors.amber : null),
                  ),
                  IconButton(
                    tooltip: 'Open link',
                    onPressed: () => openResource(context, r),
                    icon: const Icon(Icons.open_in_new, size: 20),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
