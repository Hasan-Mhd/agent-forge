import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../router/app_router.dart';
import '../theme/app_theme.dart';

/// Large tab title with subtitle, plus Search and Settings on the right.
class TabHeader extends StatelessWidget {
  const TabHeader({super.key, required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: t.headlineMedium),
                const SizedBox(height: 4),
                Text(subtitle, style: t.bodyMedium?.copyWith(color: context.forge.textMuted)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Search',
            onPressed: () => context.push(Routes.search),
            icon: const Icon(Icons.search),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: () => context.push(Routes.settings),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
    );
  }
}

/// Small rounded label, e.g. "6 labs" or "Advanced".
class Pill extends StatelessWidget {
  const Pill(this.label, {super.key, required this.color, this.icon});

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}

/// A tile describing one capability of a tab (used for tabs whose interactive
/// tools land in later build phases).
class FeatureTile extends StatelessWidget {
  const FeatureTile({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
    this.trailing,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String description;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Card(
        child: FeatureTileBody(
          icon: icon,
          color: color,
          title: title,
          description: description,
          trailing: trailing,
        ),
      );
}

/// The padded icon + text content of a [FeatureTile], without the card, for
/// use inside tappable cards.
class FeatureTileBody extends StatelessWidget {
  const FeatureTileBody({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.description,
    this.trailing,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String description;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: t.titleSmall),
                  const SizedBox(height: 4),
                  Text(description, style: t.bodySmall),
                  if (trailing != null) ...[const SizedBox(height: 10), trailing!],
                ],
              ),
            ),
          ],
        ),
      );
  }
}

/// Section label used between list groups.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
        child: Text(
          text.toUpperCase(),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(letterSpacing: 1.2),
        ),
      );
}
