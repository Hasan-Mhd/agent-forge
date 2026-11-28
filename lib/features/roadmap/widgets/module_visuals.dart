import 'package:flutter/material.dart';

/// One icon per curriculum module (index = module number − 1).
const moduleIcons = <IconData>[
  Icons.memory, // 1 Foundations
  Icons.account_tree_outlined, // 2 Automation
  Icons.edit_note, // 3 Prompting
  Icons.manage_search, // 4 RAG
  Icons.extension_outlined, // 5 Tools & MCP
  Icons.hub_outlined, // 6 Agents
  Icons.verified_user_outlined, // 7 Evals & Security
  Icons.rocket_launch_outlined, // 8 Deployment
];

IconData moduleIcon(int moduleNumber) => moduleIcons[(moduleNumber - 1) % moduleIcons.length];

/// Rounded square badge with the module icon in its accent colour.
class ModuleBadge extends StatelessWidget {
  const ModuleBadge({super.key, required this.number, required this.color, this.size = 40});

  final int number;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(size * 0.28),
        ),
        child: Icon(moduleIcon(number), color: color, size: size * 0.52),
      );
}
