import '../../../data/curriculum/models.dart';

/// Kinds drive node colours in the architecture diagram.
enum NodeKind { source, process, llm, store, human, output, guard }

class ArchNode {
  const ArchNode(this.title, this.kind, {this.detail});

  final String title;
  final NodeKind kind;
  final String? detail;
}

/// One row of the diagram; [edge] labels the arrow into this layer.
class ArchLayer {
  const ArchLayer(this.nodes, {this.edge});

  final List<ArchNode> nodes;
  final String? edge;
}

class Milestone {
  const Milestone(this.id, this.title, this.detail);

  final String id;
  final String title;
  final String detail;
}

class EvalMetric {
  const EvalMetric(this.name, this.target, this.how);

  final String name;
  final String target;
  final String how;
}

class PortfolioProject {
  const PortfolioProject({
    required this.id,
    required this.number,
    required this.title,
    required this.tagline,
    required this.level,
    required this.hours,
    required this.stack,
    required this.roi,
    required this.problem,
    required this.architecture,
    required this.milestones,
    required this.folderTree,
    required this.snippets,
    required this.features,
    required this.setup,
    required this.envVars,
    required this.metrics,
    required this.resumeBullets,
    required this.demoChecklist,
  });

  final String id;
  final int number;
  final String title;
  final String tagline;
  final Level level;
  final String hours;
  final List<String> stack;

  /// Business ROI pitch, written for a hiring manager or client.
  final String roi;
  final String problem;
  final List<ArchLayer> architecture;
  final List<Milestone> milestones;
  final String folderTree;
  final List<CodeSample> snippets;

  /// README inputs.
  final List<String> features;
  final List<String> setup;
  final Map<String, String> envVars;
  final List<EvalMetric> metrics;

  final List<String> resumeBullets;
  final List<String> demoChecklist;
}
