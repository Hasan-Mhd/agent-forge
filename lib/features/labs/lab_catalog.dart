import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// The six labs, in hub order. `id` is the route segment: `/lab/<id>`.
enum Lab {
  debugger(
    'debugger',
    'Prompt & JSON Schema Debugger',
    'Repair broken system prompts and tool schemas; the linter gives instant, rule-by-rule diagnostics.',
    Icons.data_object,
    AppColors.indigo,
  ),
  architecture(
    'architecture',
    'Agent Architecture Selector',
    '12 real business problems: choose workflow, single agent, RAG or multi-agent and get scored with reasoning.',
    Icons.account_tree_outlined,
    AppColors.emerald,
  ),
  cost(
    'cost',
    'Token & Cost Estimator',
    'Model tiers, prompt-cache savings and agent-loop growth, priced per request, day and month.',
    Icons.calculate_outlined,
    AppColors.amber,
  ),
  rag(
    'rag',
    'RAG Chunking & Retrieval Lab',
    'Tune strategy, chunk size and overlap on real documents and watch BM25 retrieval quality change.',
    Icons.view_agenda_outlined,
    AppColors.sky,
  ),
  mcp(
    'mcp',
    'MCP Tool Schema Builder',
    'Define a tool and get a validated MCP JSON Schema plus FastMCP Python boilerplate to copy.',
    Icons.build_circle_outlined,
    Color(0xFF8B5CF6),
  ),
  bugHunt(
    'bug-hunt',
    'Bug Hunt: Agent Failure Modes',
    '10 execution traces — loops, overflow, injection, ungrounded answers — find the root cause and the fix.',
    Icons.bug_report_outlined,
    AppColors.rose,
  );

  const Lab(this.id, this.title, this.description, this.icon, this.color);

  final String id;
  final String title;
  final String description;
  final IconData icon;
  final Color color;

  static Lab? byId(String id) {
    for (final l in values) {
      if (l.id == id) return l;
    }
    return null;
  }
}

/// XP keys and amounts for one-time lab awards.
abstract final class LabXp {
  static const debugger = 15;
  static const architecture = 10;
  static const rag = 15;
  static const mcp = 20;
  static const bugHunt = 20;

  static String debugKey(String challengeId) => 'lab:debug:$challengeId';
  static String archKey(String scenarioId) => 'lab:arch:$scenarioId';
  static String ragKey(String docId) => 'lab:rag:$docId';
  static const mcpKey = 'lab:mcp';
  static String bugKey(String traceId) => 'lab:bug:$traceId';
}
