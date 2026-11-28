/// Scenarios for the Agent Architecture Selector lab.
library;

enum Architecture {
  workflow('Deterministic Workflow', 'Code-controlled steps; LLM fills defined slots'),
  singleAgent('Single Agent', 'One model loops over tools until done'),
  rag('RAG Pipeline', 'Retrieve → ground → answer with citations'),
  multiAgent('Multi-Agent Graph', 'Specialised agents coordinated by a graph');

  const Architecture(this.label, this.blurb);
  final String label;
  final String blurb;
}

class ArchScenario {
  const ArchScenario({
    required this.id,
    required this.title,
    required this.brief,
    required this.constraints,
    required this.best,
    this.acceptable = const {},
    required this.why,
  });

  final String id;
  final String title;
  final String brief;
  final List<String> constraints;
  final Architecture best;

  /// Defensible alternatives that earn partial credit.
  final Set<Architecture> acceptable;

  /// Reasoning for every option.
  final Map<Architecture, String> why;

  int score(Architecture pick) => pick == best ? 2 : (acceptable.contains(pick) ? 1 : 0);
}

const archScenarios = <ArchScenario>[
  ArchScenario(
    id: 'a1',
    title: 'Invoice processing at scale',
    brief: 'Extract vendor, totals and line items from 20,000 PDF invoices a day, match them to purchase orders and post them to the ERP. Mismatches go to an accounts-payable clerk.',
    constraints: ['20k docs/day', 'Audit trail required', 'Cost per doc < 1¢'],
    best: Architecture.workflow,
    why: {
      Architecture.workflow: 'Steps are fixed: extract (structured output) → validate against the PO in code → post or route to a human queue. Cheap, auditable and testable.',
      Architecture.singleAgent: 'An agent re-decides the same fixed steps for every invoice, multiplying cost and variance with no benefit, and makes audits harder.',
      Architecture.rag: 'There is nothing to retrieve and ground an answer in; this is extraction plus deterministic matching.',
      Architecture.multiAgent: 'Massive overkill: several agents per document blow the cost budget and add failure modes to a known process.',
    },
  ),
  ArchScenario(
    id: 'a2',
    title: 'HR policy assistant',
    brief: '3,000 employees ask questions about leave, expenses and benefits. Answers must quote the current policy documents, and differ by country.',
    constraints: ['Citations required', 'Country-specific docs', 'Hallucinations unacceptable'],
    best: Architecture.rag,
    acceptable: {Architecture.singleAgent},
    why: {
      Architecture.rag: 'Classic RAG: hybrid retrieval filtered by country metadata, reranking, cited answers and an "I can\'t find this" path.',
      Architecture.singleAgent: 'Defensible as agentic RAG (the agent rewrites queries and searches twice), but start with a bounded RAG pipeline and add agency only if evals demand it.',
      Architecture.workflow: 'A fixed workflow with no retrieval can\'t answer open policy questions; you would end up building RAG anyway.',
      Architecture.multiAgent: 'No need for multiple specialists; it adds latency and cost to a single-retrieval problem.',
    },
  ),
  ArchScenario(
    id: 'a3',
    title: 'Inbound lead engine',
    brief: 'Every web-form lead is enriched (company size, industry), scored 1–5 by an LLM, upserted to HubSpot, and hot leads get a drafted email that a rep approves in Slack.',
    constraints: ['~300 leads/day', 'Human approves outreach', 'Runs in n8n'],
    best: Architecture.workflow,
    why: {
      Architecture.workflow: 'Known sequence with one LLM scoring step (enum/score schema) and one drafting step, plus a Slack HITL gate. Exactly what n8n workflows are for.',
      Architecture.singleAgent: 'Nothing open-ended here; an agent adds variance (skipped enrichment, duplicate upserts) to a predictable pipeline.',
      Architecture.rag: 'Retrieval isn\'t the core problem; enrichment uses APIs, not a document corpus.',
      Architecture.multiAgent: 'Researcher/scorer/writer agents sound impressive in a pitch but are slower, costlier and harder to debug than three workflow nodes.',
    },
  ),
  ArchScenario(
    id: 'a4',
    title: 'Failed-payment investigator',
    brief: 'When a payment fails, find the root cause by digging through application logs, Stripe events, customer records and recent deploys, then write up the evidence.',
    constraints: ['Path differs every time', 'Read-only tools', 'Engineer reviews the report'],
    best: Architecture.singleAgent,
    acceptable: {Architecture.multiAgent},
    why: {
      Architecture.singleAgent: 'Open-ended investigation with environmental feedback (each query result guides the next) and a verifiable, reviewed outcome — the textbook agent use case. Bound it with read-only tools and an iteration cap.',
      Architecture.multiAgent: 'Possible if the domains get large (separate log/billing specialists), but one agent with a handful of tools is simpler and usually enough.',
      Architecture.workflow: 'You can\'t enumerate the investigation steps in advance; a fixed workflow would miss most root causes.',
      Architecture.rag: 'Logs and events need live queries and correlation, not top-k document retrieval.',
    },
  ),
  ArchScenario(
    id: 'a5',
    title: 'Due-diligence report',
    brief: 'Produce a 15-page due-diligence report on an acquisition target: market research, financial analysis, news and litigation checks, with every claim fact-checked and cited.',
    constraints: ['Hours of research', 'Many independent sub-topics', 'Claims must be verified'],
    best: Architecture.multiAgent,
    acceptable: {Architecture.singleAgent},
    why: {
      Architecture.multiAgent: 'Orchestrator-workers: a planner splits sub-topics, researchers work in parallel with clean contexts, a fact-checker verifies citations and a writer synthesises — with checkpoints for long runs.',
      Architecture.singleAgent: 'One agent can do it, but its context fills with search results across topics; quality and speed usually improve when research is isolated in sub-agents.',
      Architecture.workflow: 'The research path depends on what is found; a fixed chain can\'t follow leads.',
      Architecture.rag: 'RAG over a fixed corpus can\'t do open web research, financial analysis and fact-checking.',
    },
  ),
  ArchScenario(
    id: 'a6',
    title: 'E-commerce support chat',
    brief: 'Customers chat about order status, returns and policies. The bot can look up orders and open returns; refunds over \$50 need a human.',
    constraints: ['Multi-turn conversation', 'Live order data', 'Approval for big refunds'],
    best: Architecture.singleAgent,
    acceptable: {Architecture.workflow},
    why: {
      Architecture.singleAgent: 'A conversational agent with a few scoped tools (get_order, open_return, search_policy) and a HITL gate on refunds handles free-form multi-turn chat well.',
      Architecture.workflow: 'A router + fixed flows per intent is a solid, cheaper alternative if intents are few and well defined — many teams start here.',
      Architecture.rag: 'Policy questions need retrieval, but order lookups and returns need tools; RAG alone is not enough.',
      Architecture.multiAgent: 'Separate agents per intent add handoff latency and loops; one agent with good tools is simpler.',
    },
  ),
  ArchScenario(
    id: 'a7',
    title: 'Nightly call-transcript digest',
    brief: 'Every night, summarise ~500 sales-call transcripts into CRM fields: pain points, competitors mentioned, next step and deal risk.',
    constraints: ['Batch, not real-time', 'Fixed output fields', 'Cost-sensitive'],
    best: Architecture.workflow,
    why: {
      Architecture.workflow: 'A scheduled batch job: one structured-output extraction per transcript (batch API discounts apply), validation, CRM upsert.',
      Architecture.singleAgent: 'No decisions to make; an agent loop only adds tokens and nondeterminism.',
      Architecture.rag: 'Each transcript fits in context; there is nothing to retrieve.',
      Architecture.multiAgent: 'Multiple agents per transcript would multiply the bill for zero quality gain.',
    },
  ),
  ArchScenario(
    id: 'a8',
    title: 'CI test-fixing bot',
    brief: 'When CI fails on a pull request, read the failure, find the cause in the repo, change the code, rerun the tests and push a fix commit for review.',
    constraints: ['Tests give feedback', 'Repo access', 'Human merges'],
    best: Architecture.singleAgent,
    why: {
      Architecture.singleAgent: 'A coding agent loop (read, grep, edit, run tests) with tests as the objective success signal is exactly where agents shine. Human review before merge contains the risk.',
      Architecture.workflow: 'Bug fixing has no fixed path; a workflow can run tests but can\'t decide what to change.',
      Architecture.rag: 'Code search helps, but the job needs editing and test execution, not just retrieval.',
      Architecture.multiAgent: 'Rarely needed; splitting one code change across agents creates merge conflicts and coordination overhead.',
    },
  ),
  ArchScenario(
    id: 'a9',
    title: 'Contract playbook review',
    brief: 'Legal reviews incoming vendor contracts: each clause must be compared with the company playbook position and flagged as acceptable, negotiable or unacceptable, citing the playbook.',
    constraints: ['~200 clauses per contract', 'Citations to playbook', 'Lawyer signs off'],
    best: Architecture.rag,
    acceptable: {Architecture.workflow},
    why: {
      Architecture.rag: 'Retrieve the matching playbook positions for each clause and generate a grounded, cited assessment — RAG at the clause level.',
      Architecture.workflow: 'A per-clause chain (classify clause type → look up playbook entry by type → assess) is a strong deterministic variant when the playbook is well structured.',
      Architecture.singleAgent: 'The steps per clause are known; agent autonomy adds variance where lawyers want consistency.',
      Architecture.multiAgent: 'A "negotiator vs reviewer" debate is entertaining but slower and harder to audit than grounded retrieval.',
    },
  ),
  ArchScenario(
    id: 'a10',
    title: 'Content localisation pipeline',
    brief: 'Marketing turns each product launch brief into a blog post, then runs brand-voice review, SEO optimisation and translation into five languages.',
    constraints: ['Same stages every time', 'Brand review is a rubric', 'Weekly volume'],
    best: Architecture.workflow,
    acceptable: {Architecture.multiAgent},
    why: {
      Architecture.workflow: 'The stages are fixed: draft → rubric-based critique loop → SEO pass → parallel translations. Roles don\'t require agents — a prompt chain with an evaluator-optimizer step does it.',
      Architecture.multiAgent: 'A crew of writer/editor/SEO agents works for demos, but adds cost and unpredictability to a known sequence.',
      Architecture.singleAgent: 'One agent deciding the order of fixed stages is unnecessary autonomy.',
      Architecture.rag: 'Brand guidelines can be injected directly; retrieval isn\'t the bottleneck.',
    },
  ),
  ArchScenario(
    id: 'a11',
    title: 'High-volume email routing',
    brief: 'Route 1M inbound support emails a month into six queues within a 300 ms budget, with the label written back to the helpdesk.',
    constraints: ['300 ms p95', '1M/month', 'Six fixed labels'],
    best: Architecture.workflow,
    why: {
      Architecture.workflow: 'One fast-model classification call with an enum schema (or a fine-tuned small classifier) inside a deterministic pipeline meets latency and cost.',
      Architecture.singleAgent: 'Agent loops blow the 300 ms budget and cost far more per email.',
      Architecture.rag: 'No retrieval needed to choose among six labels.',
      Architecture.multiAgent: 'Several model calls per email cannot meet the latency target.',
    },
  ),
  ArchScenario(
    id: 'a12',
    title: 'Incident response copilot',
    brief: 'During production incidents, investigate Kubernetes state, logs, metrics and deploy history in parallel, match runbooks, and propose remediations that an on-call engineer approves.',
    constraints: ['Several specialised domains', 'Parallel investigation', 'Every action approved'],
    best: Architecture.multiAgent,
    acceptable: {Architecture.singleAgent},
    why: {
      Architecture.multiAgent: 'A coordinator fans out to specialists (k8s, logs, metrics, runbooks) in parallel with isolated contexts, then synthesises hypotheses; remediations pass a HITL gate in a durable graph.',
      Architecture.singleAgent: 'A single agent with all tools works for smaller estates, but serial investigation is slow and its context floods during an incident.',
      Architecture.workflow: 'Incidents don\'t follow a script; a fixed workflow can only collect data, not reason across it.',
      Architecture.rag: 'Runbook retrieval is one useful tool, not the whole system.',
    },
  ),
];
