import 'project_models.dart';
import 'projects_a.dart';
import 'projects_b.dart';

export 'project_models.dart';

const portfolioProjects = <PortfolioProject>[
  projectLeadEngine,
  projectRagCopilot,
  projectMcpSuite,
  projectResearchGraph,
  projectSupportAgent,
  projectPrReviewer,
];

PortfolioProject? projectById(String id) {
  for (final p in portfolioProjects) {
    if (p.id == id) return p;
  }
  return null;
}

/// XP paid once when every milestone of a project is checked.
const projectCompletionXp = 100;
String projectXpKey(String id) => 'project:$id';
