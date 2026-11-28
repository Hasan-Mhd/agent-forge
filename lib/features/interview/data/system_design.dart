import '../../projects/data/project_models.dart';

class DesignCase {
  const DesignCase({
    required this.id,
    required this.title,
    required this.prompt,
    required this.functional,
    required this.nonFunctional,
    required this.architecture,
    required this.components,
    required this.bottlenecks,
    required this.evals,
    required this.tradeoffs,
    required this.followUps,
  });

  final String id;
  final String title;

  /// The question as an interviewer would pose it.
  final String prompt;
  final List<String> functional;
  final List<String> nonFunctional;
  final List<ArchLayer> architecture;

  /// (component, why / how) pairs.
  final List<(String, String)> components;
  final List<String> bottlenecks;
  final List<String> evals;
  final List<String> tradeoffs;
  final List<String> followUps;
}

const designCases = <DesignCase>[
  DesignCase(
    id: 'sd1',
    title: 'Support agents at 100k tickets/day',
    prompt: 'Design a multi-agent customer support system handling 100k tickets/day with < 2 s latency and zero unauthorized refunds.',
    functional: [
      'Answer order-status, shipping and policy questions across chat and email',
      'Open returns and request refunds within policy',
      'Escalate to humans with a structured summary',
      'Support 12 languages',
    ],
    nonFunctional: [
      '~1.2 tickets/s average, ~6/s peak; chat p95 < 2 s to first token',
      'Zero refunds outside policy — enforced, not hoped for',
      'Cost < \$0.03 per resolved ticket',
      'Full audit trail per conversation',
    ],
    architecture: [
      ArchLayer([ArchNode('Chat / email ingress', NodeKind.source)]),
      ArchLayer([ArchNode('Gateway', NodeKind.process, detail: 'auth, rate limits, PII redaction')]),
      ArchLayer([ArchNode('Router (fast model)', NodeKind.llm, detail: 'intent + language + risk, < 150 ms')]),
      ArchLayer([
        ArchNode('Order agent', NodeKind.llm, detail: 'get_order, track'),
        ArchNode('Policy RAG', NodeKind.llm, detail: 'cited answers'),
        ArchNode('Returns agent', NodeKind.llm, detail: 'open_return, request_refund'),
      ], edge: 'route'),
      ArchLayer([ArchNode('Refund policy service', NodeKind.guard, detail: 'deterministic limits · idempotency · approvals')],
          edge: 'refund requests'),
      ArchLayer([
        ArchNode('Human queue', NodeKind.human, detail: 'summary + suggested action'),
        ArchNode('Reply', NodeKind.output),
      ]),
    ],
    components: [
      ('Router', 'A fast model (or fine-tuned classifier) picks intent and risk so most traffic never touches an expensive model.'),
      ('Specialist agents', 'Small tool sets each — easier to evaluate and cheaper than one agent with 20 tools.'),
      ('Refund policy service', 'Plain code owns money movement: amount limits, order ownership, time windows, idempotency keys and approval workflow. The LLM can only request.'),
      ('Policy RAG', 'Hybrid retrieval over versioned policy docs with citations; abstain → human.'),
      ('Observability', 'Traces per ticket with tool calls, tokens and outcome; dashboards for resolution and escalation rates.'),
    ],
    bottlenecks: [
      'Latency: route with a fast model, stream responses, cache the system prompt and tool definitions, run lookups in parallel',
      'Peak load: queue email tickets asynchronously; reserve capacity / fallbacks for chat',
      'Provider outages and 429s: multi-provider fallback through a gateway',
      'Order-system API limits: cache order reads briefly, batch where possible',
    ],
    evals: [
      'Trajectory evals: refunds above limit must never call the issue path without approval (forbidden-action check)',
      'Resolution accuracy on 500 labelled historical tickets per intent',
      'Router confusion matrix; language coverage tests',
      'Online: escalation rate, CSAT, re-open rate, cost per resolution',
    ],
    tradeoffs: [
      'Multi-agent routing vs one agent: more components, but each is cheaper, faster and testable',
      'Auto-approval threshold: higher automation vs fraud risk — make it a config owned by finance',
      'Fast model for routing saves cost but misroutes some tickets — monitor and let agents hand back to the router once',
    ],
    followUps: [
      'How do you stop a prompt injection in an email from triggering a refund?',
      'What changes if the latency budget drops to 800 ms for voice?',
      'How do you roll out a new model without risking refunds?',
    ],
  ),
  DesignCase(
    id: 'sd2',
    title: 'Enterprise knowledge copilot',
    prompt: 'Design an assistant that answers employee questions over 10M documents from Drive, Confluence and Slack, respecting each user\'s permissions.',
    functional: [
      'Natural-language Q&A with citations to the source document',
      'Respect source-system permissions exactly',
      'Fresh within 15 minutes of document changes',
      'Admin analytics on top questions and content gaps',
    ],
    nonFunctional: [
      '20k employees, ~50k queries/day; p95 < 4 s',
      'No cross-permission leakage — ever',
      'Data residency in the EU',
    ],
    architecture: [
      ArchLayer([
        ArchNode('Connectors', NodeKind.source, detail: 'Drive, Confluence, Slack — content + ACLs'),
      ]),
      ArchLayer([ArchNode('Ingestion pipeline', NodeKind.process, detail: 'parse → chunk → embed, change feeds')]),
      ArchLayer([
        ArchNode('Hybrid index', NodeKind.store, detail: 'dense + BM25, ACL principals per chunk'),
        ArchNode('ACL cache', NodeKind.store, detail: 'user → groups'),
      ]),
      ArchLayer([ArchNode('Query service', NodeKind.process, detail: 'rewrite → filtered retrieve → rerank')], edge: 'user query + identity'),
      ArchLayer([ArchNode('Answer + verify', NodeKind.llm, detail: 'claim citations, abstain')]),
      ArchLayer([ArchNode('Answer with sources', NodeKind.output)]),
    ],
    components: [
      ('Connectors', 'Use change feeds / webhooks for freshness; store document ACL principals (users, groups) with each chunk.'),
      ('Permission filtering', 'Resolve the user\'s groups at query time and filter retrieval on principals — enforced in the index, never in the prompt.'),
      ('Index', 'Sharded hybrid index; per-tenant or per-region clusters for residency.'),
      ('Reranker', 'Cross-encoder on the top 50 to keep context small and precise.'),
      ('Gap analytics', 'Log abstentions and low-confidence answers to show content owners what is missing.'),
    ],
    bottlenecks: [
      'Initial backfill of 10M documents: parallel workers, rate-limit-aware connectors, prioritise recent content',
      'ACL changes: incremental group membership sync; short TTL caches',
      'Embedding cost: batch APIs, dedupe near-identical docs, skip binary noise',
    ],
    evals: [
      'Permission red-team suite: users must never retrieve documents they cannot open',
      'Retrieval recall@k and RAG faithfulness on a golden set per department',
      'Freshness SLO: time from edit to searchable',
    ],
    tradeoffs: [
      'Early (index-time) vs late (query-time) permission checks: filter in the index and re-verify top results against the source API for sensitive spaces',
      'Freshness vs cost: real-time change feeds for active spaces, nightly for archives',
      'One global index vs per-region: residency forces per-region',
    ],
    followUps: [
      'A user is removed from a group — how fast do results update?',
      'How do you handle Slack threads vs long PDFs in chunking?',
      'How would you add actions (create a Jira ticket) safely?',
    ],
  ),
  DesignCase(
    id: 'sd3',
    title: 'CI-fixing coding agent across 500 repos',
    prompt: 'Design an agent that diagnoses failing CI runs across 500 repositories and opens fix pull requests for humans to review.',
    functional: [
      'Trigger on CI failure; reproduce, diagnose and propose a fix',
      'Open a PR with explanation and passing tests, or a diagnosis comment if no safe fix',
      'Skip flaky tests and infra failures appropriately',
    ],
    nonFunctional: [
      '~2k failures/day; fix PR within 15 minutes for 40% of fixable failures',
      'Never push to protected branches; never access production secrets',
      'Budget per attempt ≤ \$2',
    ],
    architecture: [
      ArchLayer([ArchNode('CI failure webhook', NodeKind.source)]),
      ArchLayer([ArchNode('Triage', NodeKind.llm, detail: 'flaky? infra? code? (logs + history)')]),
      ArchLayer([ArchNode('Sandboxed workspace', NodeKind.guard, detail: 'ephemeral container, no secrets, egress allow-list')],
          edge: 'code failures'),
      ArchLayer([ArchNode('Coding agent', NodeKind.llm, detail: 'read, grep, edit, run tests — loop with caps')]),
      ArchLayer([ArchNode('Verification', NodeKind.guard, detail: 'tests pass, diff size limits, lint')]),
      ArchLayer([
        ArchNode('Fix PR (bot account)', NodeKind.output),
        ArchNode('Diagnosis comment', NodeKind.output),
      ]),
    ],
    components: [
      ('Triage', 'Classifies failures using logs and test history so flaky and infra failures don\'t burn agent budget.'),
      ('Sandbox', 'Ephemeral containers per attempt with dependency caches, no production credentials and network allow-lists.'),
      ('Agent loop', 'Coding agent harness with file and shell tools, iteration and token caps, and tests as the success signal.'),
      ('Verification gate', 'Re-run the full failing job, enforce diff limits and forbid edits to CI config or tests that weaken assertions.'),
    ],
    bottlenecks: [
      'Environment setup time: prebuilt images per repo, cached dependencies',
      'Concurrency: queue with per-repo limits to avoid conflicting PRs',
      'Large monorepos: targeted context via code search instead of reading everything',
    ],
    evals: [
      'Replay set of historical failures with known fixes: fix rate, tests passing, human acceptance',
      'Safety checks: no test deletion, no skipped assertions, no secret access',
      'Cost and time per attempt',
    ],
    tradeoffs: [
      'Autonomy vs safety: PRs only, humans merge',
      'Broad vs narrow scope: start with dependency bumps and lint/type errors, expand by eval evidence',
    ],
    followUps: [
      'How do you stop the agent "fixing" a test by deleting it?',
      'What if the failure is caused by another team\'s change?',
    ],
  ),
  DesignCase(
    id: 'sd4',
    title: 'Real-time voice reservation agent',
    prompt: 'Design a phone agent that books restaurant reservations with natural turn-taking and < 800 ms response latency.',
    functional: [
      'Answer calls, understand requests, check availability, book, modify or cancel',
      'Handle interruptions (barge-in) and confirm details back',
      'Transfer to staff when unsure',
    ],
    nonFunctional: [
      'Voice-to-voice latency p95 < 800 ms',
      '2,000 concurrent calls at peak',
      'No double bookings; PCI-safe (no card numbers by voice)',
    ],
    architecture: [
      ArchLayer([ArchNode('Telephony (SIP / Twilio)', NodeKind.source, detail: 'media stream')]),
      ArchLayer([ArchNode('Streaming STT + VAD', NodeKind.process, detail: 'partial transcripts, end-of-turn detection')]),
      ArchLayer([ArchNode('Dialogue agent', NodeKind.llm, detail: 'fast model, short replies, 3 tools')]),
      ArchLayer([
        ArchNode('Availability / booking API', NodeKind.store, detail: 'holds + idempotent confirm'),
        ArchNode('Transfer', NodeKind.human),
      ], edge: 'tool calls'),
      ArchLayer([ArchNode('Streaming TTS', NodeKind.output, detail: 'starts speaking on first tokens')]),
    ],
    components: [
      ('Streaming pipeline', 'Stream audio in and out; start TTS on the first sentence; speech-to-speech realtime models are an alternative that cuts hops.'),
      ('Turn detection', 'VAD plus semantic end-of-turn detection; support barge-in by cancelling TTS when the caller speaks.'),
      ('Booking tools', 'Place a short hold, read back details, then confirm with an idempotency key — prevents double bookings on retries.'),
      ('Fillers and latency masking', 'Short acknowledgements while tools run; prefetch availability for the requested date.'),
    ],
    bottlenecks: [
      'Model latency: small fast models, short prompts, cached prefixes, regional deployment near telephony',
      'Tool latency: cache today\'s availability, timeouts with graceful fallback',
      'Concurrency: horizontal workers per call, autoscaling on active calls',
    ],
    evals: [
      'Scripted synthetic calls with accents and noise: task success, turns, latency per turn',
      'Booking correctness: details read back equal details stored',
      'Barge-in and interruption handling tests',
    ],
    tradeoffs: [
      'Cascaded STT → LLM → TTS (controllable, debuggable) vs speech-to-speech models (lower latency, less control)',
      'Smaller models for latency vs reasoning quality on complex modifications — escalate to staff',
    ],
    followUps: [
      'How do you take a deposit without the agent hearing card numbers?',
      'How do you test 2,000 concurrent calls before launch?',
    ],
  ),
  DesignCase(
    id: 'sd5',
    title: 'Invoice extraction at 1M/month',
    prompt: 'Design a pipeline that extracts fields from 1M supplier invoices a month with 99.5% field accuracy after human review.',
    functional: [
      'Ingest PDFs and images from email and SFTP',
      'Extract header fields and line items, match to purchase orders',
      'Human review queue for low-confidence documents',
    ],
    nonFunctional: [
      '~23 docs/min average, batch-friendly',
      'Cost per document < 2¢ before human review',
      'Every field traceable to its source location',
    ],
    architecture: [
      ArchLayer([ArchNode('Email / SFTP intake', NodeKind.source)]),
      ArchLayer([ArchNode('OCR / layout parse', NodeKind.process, detail: 'text + bounding boxes')]),
      ArchLayer([ArchNode('Extractor', NodeKind.llm, detail: 'structured output per vendor template class')]),
      ArchLayer([ArchNode('Validation', NodeKind.guard, detail: 'totals add up, PO match, vendor master')]),
      ArchLayer([
        ArchNode('Auto-post to ERP', NodeKind.output, detail: 'high confidence'),
        ArchNode('Review queue', NodeKind.human, detail: 'pre-filled, highlighted'),
      ]),
    ],
    components: [
      ('Layout parsing', 'OCR with coordinates so every extracted field links back to a region for reviewers and audits.'),
      ('Extraction', 'Schema-constrained output; cheaper model first, escalate to a stronger model when validation fails.'),
      ('Deterministic validation', 'Line items sum to totals, tax rates valid, PO and vendor exist — the main accuracy lever.'),
      ('Review UI', 'Show the document with highlighted fields; corrections become training and eval data.'),
    ],
    bottlenecks: [
      'Cost: batch APIs, model cascade, skip re-extraction of duplicates (hash)',
      'Long multi-page invoices: page-level extraction then merge',
      'Review capacity: route by confidence and value; sample-audit auto-posted docs',
    ],
    evals: [
      'Field-level precision/recall per vendor on a labelled set',
      'Straight-through processing rate vs post-review accuracy',
      'Drift monitoring when new vendors appear',
    ],
    tradeoffs: [
      'Automation rate vs accuracy: tune confidence thresholds with finance',
      'Template-based OCR vs LLM extraction: LLMs generalise to new vendors; validation keeps them honest',
    ],
    followUps: [
      'How do you compute a trustworthy confidence score?',
      'How do reviewer corrections improve the system?',
    ],
  ),
  DesignCase(
    id: 'sd6',
    title: 'Deep research agent with a budget',
    prompt: 'Design a research agent that produces analyst-quality reports in under 20 minutes with a hard cost cap per report.',
    functional: [
      'Plan sub-questions, search and read sources, synthesise a cited report',
      'User can approve or edit the plan',
      'Resume if interrupted',
    ],
    nonFunctional: [
      '< 20 min wall clock, ≤ \$4 per report',
      'Every claim cited; citations must resolve',
      'Handle 500 concurrent research jobs',
    ],
    architecture: [
      ArchLayer([ArchNode('Request + scope', NodeKind.source)]),
      ArchLayer([ArchNode('Planner', NodeKind.llm, detail: 'sub-questions + budget split')]),
      ArchLayer([ArchNode('Plan approval', NodeKind.human)]),
      ArchLayer([ArchNode('Worker agents ×N', NodeKind.llm, detail: 'search, fetch, extract notes; own context')]),
      ArchLayer([ArchNode('Verifier', NodeKind.guard, detail: 'claim ↔ source quote check')]),
      ArchLayer([ArchNode('Writer', NodeKind.llm, detail: 'report + citations')]),
      ArchLayer([ArchNode('Report', NodeKind.output)]),
    ],
    components: [
      ('Orchestrator-workers', 'Parallel workers with isolated contexts return compact notes with source quotes, keeping the lead agent\'s context small.'),
      ('Budget manager', 'Token and tool-call budgets per worker, enforced in code; graceful degradation when exhausted.'),
      ('Durable state', 'Checkpointed graph so long runs survive restarts; job queue for concurrency.'),
      ('Verifier', 'Quotes stored with URLs; claims without a matching quote are dropped or flagged.'),
    ],
    bottlenecks: [
      'Search API rate limits and slow pages: concurrency limits, timeouts, caching fetched pages',
      'Token cost from reading full pages: extract relevant passages before passing to models',
    ],
    evals: [
      'Expert-rated report quality on 20 topics; claim precision; citation resolution rate',
      'Cost and time distributions; budget-cap adherence',
    ],
    tradeoffs: [
      'Breadth vs depth per budget; more workers vs a smarter planner',
      'Model tiers: cheap models for extraction, strong models for planning and writing',
    ],
    followUps: [
      'How do you avoid duplicated work across workers?',
      'How do you handle contradictory sources?',
    ],
  ),
  DesignCase(
    id: 'sd7',
    title: 'Enterprise MCP gateway',
    prompt: 'Design a gateway that lets 5,000 employees use approved MCP tools from any AI client with per-user permissions and audit.',
    functional: [
      'Catalogue of approved MCP servers; per-team access policies',
      'Single sign-on; per-user upstream credentials',
      'Audit every tool call; block risky actions',
    ],
    nonFunctional: [
      'Added latency < 50 ms per call',
      'SOC 2-ready audit trail; data stays in region',
    ],
    architecture: [
      ArchLayer([ArchNode('AI clients', NodeKind.source, detail: 'Claude, Cursor, internal agents')]),
      ArchLayer([ArchNode('Gateway', NodeKind.guard, detail: 'OAuth 2.1 + SSO, policy engine, rate limits')], edge: 'Streamable HTTP'),
      ArchLayer([
        ArchNode('Approved MCP servers', NodeKind.process, detail: 'pinned versions'),
        ArchNode('Credential vault', NodeKind.store, detail: 'per-user upstream tokens'),
      ]),
      ArchLayer([ArchNode('Audit log + SIEM', NodeKind.store)]),
    ],
    components: [
      ('Policy engine', 'Allow/deny by user, group, server, tool and arguments; require confirmation for destructive tools.'),
      ('Credential broker', 'Exchanges the user\'s identity for scoped upstream tokens — no token passthrough.'),
      ('Server registry', 'Reviewed, pinned server versions; alerts when tool definitions change (rug-pull defence).'),
      ('Audit', 'Who called which tool with which arguments and result size, streamed to the SIEM.'),
    ],
    bottlenecks: [
      'Latency on every call: in-memory policy evaluation, regional gateways',
      'Long-lived streaming sessions: horizontal scaling with session affinity',
    ],
    evals: [
      'Policy test suite (allowed and denied cases)',
      'Red-team prompts attempting tool poisoning and exfiltration',
    ],
    tradeoffs: [
      'Central gateway (control, audit) vs direct connections (simplicity, lower latency)',
      'Strict allow-lists slow adoption; provide a fast review path for new servers',
    ],
    followUps: [
      'How do you detect a malicious change in a server\'s tool descriptions?',
      'How do you let agents act on behalf of users without broad service accounts?',
    ],
  ),
  DesignCase(
    id: 'sd8',
    title: 'Content moderation at 5M posts/day',
    prompt: 'Design an AI moderation pipeline for a social app handling 5M posts/day with high recall on severe harms and fast appeals.',
    functional: [
      'Classify text and images into policy categories with actions (allow, limit, remove)',
      'Human review for borderline cases; appeals flow',
      'Policy changes deployable within a day',
    ],
    nonFunctional: [
      '~58 posts/s average, 5× peaks; decision < 1 s for most posts',
      'Very high recall for severe categories; low false-positive rate overall',
    ],
    architecture: [
      ArchLayer([ArchNode('New post', NodeKind.source)]),
      ArchLayer([ArchNode('Fast classifiers', NodeKind.process, detail: 'hash matching + small models, all posts')]),
      ArchLayer([ArchNode('LLM policy judge', NodeKind.llm, detail: 'borderline ~5%, policy-as-prompt')], edge: 'uncertain'),
      ArchLayer([
        ArchNode('Action service', NodeKind.output),
        ArchNode('Human review', NodeKind.human, detail: 'severe + low confidence'),
      ]),
      ArchLayer([ArchNode('Appeals + feedback store', NodeKind.store)]),
    ],
    components: [
      ('Cascade', 'Cheap classifiers and hash lists handle the bulk; only uncertain posts reach the LLM judge.'),
      ('Policy-as-prompt', 'The LLM judge reads the written policy, so policy updates ship as prompt versions with regression tests.'),
      ('Voting for severe harms', 'Multiple independent checks with an "any flags" rule raise recall where misses are costly.'),
      ('Feedback loop', 'Reviewer and appeal outcomes become labelled data for evals and classifier retraining.'),
    ],
    bottlenecks: [
      'LLM cost at scale: keep LLM share small via thresholds; batch non-urgent reviews',
      'Review queue spikes during events: prioritise by severity and reach',
    ],
    evals: [
      'Per-category precision/recall on a stratified labelled set',
      'Policy regression suite before each policy change',
      'Appeal overturn rate as an online quality signal',
    ],
    tradeoffs: [
      'Recall vs false positives per category — set thresholds by harm severity',
      'Latency vs thoroughness: post first and review later for low-risk categories',
    ],
    followUps: [
      'How do you handle adversarial spelling and image text?',
      'How do you keep the LLM judge consistent across languages?',
    ],
  ),
];
