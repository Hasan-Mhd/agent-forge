import '../../../data/curriculum/models.dart';
import 'project_models.dart';

const projectLeadEngine = PortfolioProject(
  id: 'p1',
  number: 1,
  title: 'Autonomous Lead Enrichment & Outreach Engine',
  tagline: 'Every inbound lead enriched, scored and answered in minutes — with a human approving every email.',
  level: Level.intermediate,
  hours: '20–30 h',
  stack: ['n8n', 'Webhooks', 'Claude API', 'HubSpot', 'Slack', 'Postgres', 'Docker'],
  roi:
      'B2B teams lose deals because inbound leads wait hours for a reply. This engine cuts response time from '
      'hours to minutes and removes most manual SDR research, while a Slack approval gate keeps humans in control '
      'of every outbound email. Typical impact: 40–60 SDR hours saved per month and a measurable lift in '
      'lead-to-meeting rate.',
  problem:
      'A web form posts leads to n8n. The workflow deduplicates, enriches the company from its domain, scores '
      'intent with a schema-validated LLM call, upserts HubSpot, and asks a rep in Slack to approve a drafted '
      'first email for hot leads.',
  architecture: [
    ArchLayer([ArchNode('Web form / Typeform', NodeKind.source, detail: 'POST webhook')]),
    ArchLayer([ArchNode('n8n Webhook', NodeKind.process, detail: 'HMAC check · idempotency key in Postgres')],
        edge: 'lead JSON'),
    ArchLayer([
      ArchNode('Enrichment', NodeKind.process, detail: 'domain → size, industry, site summary'),
      ArchNode('LLM scoring', NodeKind.llm, detail: 'strict JSON: score 1–5, intent, reasons'),
    ], edge: 'dedup passed'),
    ArchLayer([
      ArchNode('HubSpot upsert', NodeKind.store, detail: 'search by email → patch / create'),
      ArchNode('Router', NodeKind.process, detail: 'hot ≥ 4 · nurture · spam'),
    ], edge: 'Lead{score, intent}'),
    ArchLayer([ArchNode('Slack approval', NodeKind.human, detail: 'Approve / Edit / Reject buttons')],
        edge: 'hot leads + draft'),
    ArchLayer([
      ArchNode('Gmail send', NodeKind.output),
      ArchNode('Run log + metrics', NodeKind.store, detail: 'Postgres'),
    ], edge: 'approved'),
    ArchLayer([ArchNode('Error workflow', NodeKind.guard, detail: 'Slack alert + dead-letter table')],
        edge: 'any node fails'),
  ],
  milestones: [
    Milestone('infra', 'Self-host n8n in queue mode', 'docker compose with Postgres, Redis, one worker, HTTPS reverse proxy and a backed-up N8N_ENCRYPTION_KEY.'),
    Milestone('webhook', 'Production webhook with idempotency', 'Verify a shared-secret HMAC, derive a key from the form submission id, insert-or-skip in Postgres.'),
    Milestone('enrich', 'Company enrichment', 'HTTP Request node to an enrichment API (or fetch + summarise the homepage) with retry, timeout and a fallback when the domain is a free-mail provider.'),
    Milestone('score', 'Schema-validated LLM scoring', 'Structured output with enum intent, score 1–5 and a one-sentence reason; validate in a Code node and route invalid output to the error path.'),
    Milestone('crm', 'HubSpot upsert', 'Search contacts by email, patch or create, store the HubSpot id back on the run log.'),
    Milestone('hitl', 'Slack approval gate', 'Block Kit message with the draft and Approve / Reject buttons; the interaction webhook resumes the flow.'),
    Milestone('send', 'Send and log', 'Send the approved email via Gmail, log every step with run id, latency and token cost.'),
    Milestone('errors', 'Error workflow + alerts', 'Central Error Trigger workflow posting failures to Slack and writing the payload to a dead-letter table for replay.'),
    Milestone('eval', 'Scoring eval set', 'Score 50 historical leads labelled by a senior SDR; report agreement and confusion between hot and nurture.'),
    Milestone('ship', 'README, diagram and demo video', 'Generate the README in this app, add the architecture image and record the 2-minute demo.'),
  ],
  folderTree: r'''lead-engine/
├── docker-compose.yml        # n8n main + worker, Postgres, Redis
├── .env.example              # N8N_ENCRYPTION_KEY, WEBHOOK_SECRET, ...
├── workflows/
│   ├── lead-intake.json      # exported n8n workflow
│   ├── slack-approval.json
│   └── error-handler.json
├── prompts/
│   └── lead-scoring.md       # versioned system prompt
├── sql/
│   └── 001_runs.sql          # idempotency + run log tables
├── evals/
│   ├── leads_labelled.csv    # 50 historical leads + SDR label
│   └── score_agreement.py
└── docs/architecture.png''',
  snippets: [
    CodeSample(
      title: 'Scoring output schema (Structured Output Parser / strict mode)',
      language: 'json',
      filename: 'prompts/lead-score.schema.json',
      code: r'''{
  "type": "object",
  "properties": {
    "intent": {"type": "string", "enum": ["demo", "pricing", "support", "partnership", "spam"]},
    "score": {"type": "integer", "description": "Purchase intent 1 (cold) to 5 (ready to buy)"},
    "company_size": {"type": ["string", "null"], "enum": ["1-10", "11-50", "51-200", "201-1000", "1000+", null]},
    "reason": {"type": "string", "description": "One sentence citing the lead's own words"},
    "draft_email": {"type": ["string", "null"], "description": "Only when score >= 4, max 120 words"}
  },
  "required": ["intent", "score", "company_size", "reason", "draft_email"],
  "additionalProperties": false
}''',
    ),
    CodeSample(
      title: 'Code node: idempotency key + validation guard',
      language: 'javascript',
      code: r'''// Run Once for Each Item — after the Webhook node
const crypto = require('crypto');
const lead = $json.body;

if (!lead?.email || !lead.email.includes('@')) {
  throw new Error(`Invalid lead payload: ${JSON.stringify(lead).slice(0, 200)}`);
}

const email = lead.email.trim().toLowerCase();
const key = crypto
  .createHash('sha256')
  .update(`${lead.submission_id ?? ''}:${email}`)
  .digest('hex');

return {
  json: {
    idempotency_key: key,           // next node: INSERT ... ON CONFLICT DO NOTHING
    email,
    domain: email.split('@')[1],
    message: (lead.message ?? '').slice(0, 4000),
    received_at: $now.toISO(),
    run_id: $execution.id,
  },
};''',
      note: 'Enable built-in modules for Code nodes with NODE_FUNCTION_ALLOW_BUILTIN=crypto.',
    ),
  ],
  features: [
    'Webhook intake with HMAC verification and idempotent processing',
    'Company enrichment with graceful fallback for free-mail domains',
    'Schema-validated LLM lead scoring (intent, score, reason, draft)',
    'HubSpot upsert with deduplication by email',
    'Slack human-in-the-loop approval before any outbound email',
    'Central error workflow with alerts and a replayable dead-letter table',
  ],
  setup: [
    'cp .env.example .env   # set N8N_ENCRYPTION_KEY, WEBHOOK_SECRET, POSTGRES_PASSWORD',
    'docker compose up -d',
    r'psql "$DATABASE_URL" -f sql/001_runs.sql',
    'Import workflows/*.json in n8n, add HubSpot, Slack, Gmail and LLM credentials, activate',
  ],
  envVars: {
    'N8N_ENCRYPTION_KEY': 'Encrypts stored credentials — back it up',
    'WEBHOOK_SECRET': 'Shared secret for the form HMAC signature',
    'WEBHOOK_URL': 'Public HTTPS base URL of n8n',
    'POSTGRES_PASSWORD': 'Database password',
  },
  metrics: [
    EvalMetric('Score agreement with senior SDR', '≥ 85%', '50 labelled historical leads'),
    EvalMetric('Median time to first reply', '< 5 min', 'run log timestamps'),
    EvalMetric('Duplicate CRM contacts created', '0', 'replay each lead twice'),
    EvalMetric('LLM cost per lead', '< \$0.01', 'token usage in run log'),
  ],
  resumeBullets: [
    'Built a self-hosted n8n lead engine (webhooks, Postgres, Redis queue mode) that enriches, scores and routes inbound leads, cutting median first-response time from hours to under 5 minutes.',
    'Designed schema-validated LLM lead scoring with 85%+ agreement with senior SDR labels on a 50-lead eval set, at under \$0.01 per lead.',
    'Implemented Slack human-in-the-loop approval, idempotent processing and a central error workflow, achieving zero duplicate CRM records and full auditability.',
  ],
  demoChecklist: [
    'Open with the business problem and the before/after response time (10 s)',
    'Submit a real-looking form and show the n8n execution live',
    'Show the structured score and reason in the run log',
    'Approve the drafted email from Slack on camera',
    'Submit the same form again to prove idempotency',
    'Break an API key to show the error workflow alert, then close with eval numbers',
  ],
);

const projectRagCopilot = PortfolioProject(
  id: 'p2',
  number: 2,
  title: 'Enterprise Policy & Support Agentic RAG Copilot',
  tagline: 'Cited answers from company policy, with permission-aware retrieval and a verified-citations guarantee.',
  level: Level.advanced,
  hours: '35–50 h',
  stack: ['Python', 'FastAPI', 'Qdrant', 'Hybrid search', 'Reranking', 'Claude API', 'RAGAS', 'Presidio'],
  roi:
      'HR, IT and support teams answer the same policy questions every day. A grounded copilot deflects 30–50% '
      'of those tickets with answers employees can trust because every claim is cited and verified — and it '
      'says "I don\'t know" instead of guessing.',
  problem:
      'Ingest policy PDFs and help-centre pages, retrieve with hybrid dense + sparse search filtered by the '
      'user\'s department and country, rerank, answer with claim-level citations, verify each citation, and '
      'abstain or hand off when evidence is insufficient.',
  architecture: [
    ArchLayer([ArchNode('Policy PDFs + help centre', NodeKind.source)]),
    ArchLayer([ArchNode('Ingestion', NodeKind.process, detail: 'Docling parse → header-aware chunks → contextual headers')],
        edge: 'nightly sync'),
    ArchLayer([ArchNode('Qdrant', NodeKind.store, detail: 'dense + sparse vectors, ACL payload')],
        edge: 'embed + index'),
    ArchLayer([ArchNode('FastAPI /ask', NodeKind.source, detail: 'SSO user → department, country')],
        edge: 'query time'),
    ArchLayer([ArchNode('Input guard', NodeKind.guard, detail: 'PII redaction · injection classifier')]),
    ArchLayer([
      ArchNode('Query rewrite', NodeKind.llm, detail: 'standalone query'),
      ArchNode('Hybrid retrieve', NodeKind.process, detail: 'RRF, ACL filter, top-40'),
      ArchNode('Rerank', NodeKind.process, detail: 'cross-encoder → top-5'),
    ]),
    ArchLayer([ArchNode('Answer + citations', NodeKind.llm, detail: 'claims → chunk ids')]),
    ArchLayer([ArchNode('Citation verifier', NodeKind.guard, detail: 'ids exist + judge support')]),
    ArchLayer([
      ArchNode('Grounded answer', NodeKind.output),
      ArchNode('Abstain → ticket', NodeKind.human),
    ]),
  ],
  milestones: [
    Milestone('corpus', 'Assemble a realistic corpus', '30–60 public policy / help-centre documents across 2+ countries with overlapping topics.'),
    Milestone('ingest', 'Layout-aware ingestion', 'Parse PDFs with Docling or Unstructured, split by headings, keep tables whole, prepend "Doc > Section" headers.'),
    Milestone('index', 'Hybrid index in Qdrant', 'Dense embeddings + sparse (BM25/SPLADE) vectors with department and country payload fields.'),
    Milestone('retrieve', 'Hybrid retrieval with ACL filters', 'Prefetch dense and sparse, fuse with RRF, filter by the caller\'s permissions.'),
    Milestone('rerank', 'Cross-encoder reranking', 'Rerank top-40 to top-5; measure recall@5 before and after.'),
    Milestone('answer', 'Cited answer generation', 'Structured output of claims with chunk ids and an insufficient_evidence status.'),
    Milestone('verify', 'Citation verification', 'Reject unknown ids, judge claim support with a fast model, drop or regenerate unsupported claims.'),
    Milestone('guard', 'Guardrails', 'Presidio PII redaction on input/output, injection classifier on queries and retrieved text.'),
    Milestone('evals', 'RAGAS + golden set', '100 labelled questions incl. unanswerable ones; track faithfulness, context recall and abstention accuracy in CI.'),
    Milestone('ship', 'API, tracing and demo', 'FastAPI with SSE streaming, OpenTelemetry traces in Phoenix, README and demo video.'),
  ],
  folderTree: r'''policy-copilot/
├── app/
│   ├── main.py              # FastAPI: /ask (SSE), /healthz
│   ├── retrieval.py         # hybrid query + rerank
│   ├── answer.py            # cited generation + verifier
│   ├── guards.py            # Presidio + injection checks
│   └── settings.py
├── ingest/
│   ├── parse.py             # Docling → sections
│   ├── chunk.py             # header-aware chunks
│   └── index.py             # Qdrant upsert (dense + sparse)
├── evals/
│   ├── golden.jsonl         # question, reference, evidence ids
│   └── run_ragas.py
├── tests/
├── docker-compose.yml       # api, qdrant, phoenix
└── pyproject.toml''',
  snippets: [
    CodeSample(
      title: 'Hybrid retrieval with RRF fusion and ACL filtering (Qdrant)',
      language: 'python',
      filename: 'app/retrieval.py',
      code: r'''from qdrant_client import QdrantClient, models

client = QdrantClient(url="http://qdrant:6333")

def acl_filter(department: str, country: str) -> models.Filter:
    return models.Filter(must=[
        models.FieldCondition(key="departments", match=models.MatchAny(any=[department, "all"])),
        models.FieldCondition(key="countries", match=models.MatchAny(any=[country, "global"])),
    ])

def hybrid_search(dense: list[float], sparse: models.SparseVector,
                  department: str, country: str, limit: int = 40):
    acl = acl_filter(department, country)
    return client.query_points(
        collection_name="policies",
        prefetch=[
            models.Prefetch(query=dense, using="dense", filter=acl, limit=limit),
            models.Prefetch(query=sparse, using="sparse", filter=acl, limit=limit),
        ],
        query=models.FusionQuery(fusion=models.Fusion.RRF),
        limit=limit,
        with_payload=True,
    ).points''',
    ),
    CodeSample(
      title: 'Answer contract with an explicit abstain path',
      language: 'python',
      filename: 'app/answer.py',
      code: r'''from typing import Literal
from pydantic import BaseModel, Field

class Claim(BaseModel):
    text: str
    chunk_ids: list[str] = Field(min_length=1)

class Answer(BaseModel):
    status: Literal["answered", "insufficient_evidence"]
    claims: list[Claim]
    follow_up: str | None = Field(
        description="Question to ask the user, or the team to contact, when evidence is missing")

def verified(answer: Answer, chunks: dict[str, str], judge) -> Answer:
    keep = [c for c in answer.claims
            if all(i in chunks for i in c.chunk_ids)
            and judge(claim=c.text, evidence=[chunks[i] for i in c.chunk_ids])]
    if not keep:
        return Answer(status="insufficient_evidence", claims=[],
                      follow_up=answer.follow_up or "Contact HR via the People portal.")
    return answer.model_copy(update={"claims": keep})''',
    ),
  ],
  features: [
    'Layout-aware ingestion with header-aware chunks and contextual headers',
    'Hybrid dense + sparse retrieval with RRF fusion and permission filters',
    'Cross-encoder reranking (top-40 → top-5)',
    'Claim-level citations with programmatic and LLM-judge verification',
    'Explicit abstain-and-handoff path for unanswerable questions',
    'PII redaction and prompt-injection guards; OpenTelemetry tracing',
  ],
  setup: [
    'cp .env.example .env',
    'docker compose up -d qdrant phoenix',
    'uv sync',
    'uv run python -m ingest.index --source ./corpus',
    'uv run uvicorn app.main:app --reload',
    'uv run python evals/run_ragas.py',
  ],
  envVars: {
    'ANTHROPIC_API_KEY': 'Model provider key (server-side only)',
    'QDRANT_URL': 'Vector database URL',
    'EMBEDDING_MODEL': 'Dense embedding model id',
    'OTEL_EXPORTER_OTLP_ENDPOINT': 'Phoenix / tracing endpoint',
  },
  metrics: [
    EvalMetric('Faithfulness (RAGAS)', '≥ 0.90', '100-question golden set'),
    EvalMetric('Context recall@5', '≥ 0.85', 'labelled evidence chunks'),
    EvalMetric('Correct abstention on unanswerable', '≥ 90%', '20 unanswerable questions'),
    EvalMetric('p95 latency to first token', '< 2.5 s', 'Phoenix traces'),
  ],
  resumeBullets: [
    'Built an agentic RAG copilot (FastAPI, Qdrant hybrid search, cross-encoder reranking) answering policy questions with verified claim-level citations and permission-aware retrieval.',
    'Raised RAGAS faithfulness to 0.90+ and context recall@5 to 0.85+ on a 100-question golden set through header-aware chunking, RRF fusion and reranking.',
    'Implemented citation verification, an explicit abstain-and-handoff path and PII/injection guardrails, achieving 90%+ correct abstention on unanswerable questions.',
  ],
  demoChecklist: [
    'Ask a common policy question and show the streamed, cited answer',
    'Tap a citation to show the exact source passage',
    'Ask the same question as a user from another country — different, correct answer',
    'Ask something the corpus cannot answer and show the graceful abstain',
    'Try a prompt injection and show the guard blocking it',
    'Close on the RAGAS dashboard and a Phoenix trace',
  ],
);

const projectMcpSuite = PortfolioProject(
  id: 'p3',
  number: 3,
  title: 'Custom Multi-Tool MCP Server Suite',
  tagline: 'One secure MCP server that gives Claude and Cursor read access to Notion, PostgreSQL and GitHub.',
  level: Level.intermediate,
  hours: '20–30 h',
  stack: ['Python', 'FastMCP', 'Notion API', 'PostgreSQL', 'GitHub API', 'OAuth / env secrets', 'pytest'],
  roi:
      'Engineers and PMs waste time copying context between tools. A governed MCP server lets any AI client '
      'query specs in Notion, metrics in Postgres and issues in GitHub with least-privilege credentials and an '
      'audit trail — the integration layer companies are now hiring for.',
  problem:
      'Build a FastMCP server exposing tools, resources and prompts across three systems, usable over stdio '
      'locally and Streamable HTTP remotely, with credentials kept server-side, inputs validated and every call '
      'audited.',
  architecture: [
    ArchLayer([
      ArchNode('Claude Desktop / Code', NodeKind.source),
      ArchNode('Cursor', NodeKind.source),
    ]),
    ArchLayer([ArchNode('MCP transport', NodeKind.process, detail: 'stdio locally · Streamable HTTP + OAuth remotely')],
        edge: 'JSON-RPC 2.0'),
    ArchLayer([ArchNode('FastMCP server', NodeKind.process, detail: 'tools · resources · prompts')]),
    ArchLayer([ArchNode('Policy layer', NodeKind.guard, detail: 'input validation · row limits · audit log')]),
    ArchLayer([
      ArchNode('Notion API', NodeKind.store, detail: 'shared pages only'),
      ArchNode('Postgres', NodeKind.store, detail: 'read-only role, timeouts'),
      ArchNode('GitHub API', NodeKind.store, detail: 'fine-grained token'),
    ], edge: 'server-side credentials'),
  ],
  milestones: [
    Milestone('skeleton', 'FastMCP skeleton + Inspector', 'One hello tool, run with uv, verified in the MCP Inspector.'),
    Milestone('notion', 'Notion tools', 'search_pages and get_page (blocks → Markdown) with an integration shared to a test workspace.'),
    Milestone('postgres', 'Postgres tools', 'list_tables resource, run_readonly_query with a read-only role, statement timeout and 200-row cap.'),
    Milestone('github', 'GitHub tools', 'list_open_issues, get_pull_request, search_code with a fine-grained, repo-scoped token.'),
    Milestone('prompts', 'Prompts and resources', 'A weekly_status prompt that combines all three sources; schema resources for the database.'),
    Milestone('security', 'Security hardening', 'Env/secret-manager credentials, input validation, output size limits, structured audit log.'),
    Milestone('tests', 'Tests', 'pytest unit tests for each tool with mocked HTTP and a test database.'),
    Milestone('remote', 'Remote deployment', 'Streamable HTTP behind HTTPS with OAuth (or an auth gateway) on Cloud Run or Fly.io.'),
    Milestone('clients', 'Client integration', 'Configs and screenshots for Claude Desktop, Claude Code and Cursor.'),
    Milestone('ship', 'README and demo', 'Document every tool, its scopes and risks; record the cross-tool demo.'),
  ],
  folderTree: r'''mcp-suite/
├── src/mcp_suite/
│   ├── server.py            # FastMCP app, registers modules
│   ├── notion_tools.py
│   ├── db_tools.py
│   ├── github_tools.py
│   ├── audit.py             # structured JSON audit log (stderr)
│   └── settings.py          # pydantic-settings, env only
├── tests/
│   ├── test_db_tools.py
│   └── test_github_tools.py
├── deploy/
│   ├── Dockerfile
│   └── cloudrun.yaml
├── examples/claude_desktop_config.json
└── pyproject.toml''',
  snippets: [
    CodeSample(
      title: 'Read-only SQL tool with hard limits',
      language: 'python',
      filename: 'src/mcp_suite/db_tools.py',
      code: r'''import re
import asyncpg
from mcp.server.fastmcp import FastMCP

FORBIDDEN = re.compile(r"\b(insert|update|delete|drop|alter|grant|truncate|copy)\b", re.I)
MAX_ROWS = 200

def register(mcp: FastMCP, dsn: str) -> None:
    @mcp.tool()
    async def run_readonly_query(sql: str) -> dict:
        """Run a single read-only SELECT against the analytics database.
        Returns at most 200 rows. Use list_tables first to see the schema."""
        if not sql.lstrip().lower().startswith(("select", "with")) or FORBIDDEN.search(sql):
            raise ValueError("Only single SELECT/WITH statements are allowed.")
        conn = await asyncpg.connect(dsn, server_settings={
            "default_transaction_read_only": "on",   # defence in depth
            "statement_timeout": "5000",
        })
        try:
            rows = await conn.fetch(f"SELECT * FROM ({sql.rstrip(';')}) q LIMIT {MAX_ROWS + 1}")
        finally:
            await conn.close()
        return {"rows": [dict(r) for r in rows[:MAX_ROWS]],
                "truncated": len(rows) > MAX_ROWS}''',
      note: 'The database role itself must be read-only too — the regex and transaction setting are extra layers, not the main control.',
    ),
    CodeSample(
      title: 'Client config (Claude Desktop)',
      language: 'json',
      filename: 'examples/claude_desktop_config.json',
      code: r'''{
  "mcpServers": {
    "work-suite": {
      "command": "uv",
      "args": ["run", "--directory", "/path/to/mcp-suite", "mcp-suite"],
      "env": {
        "NOTION_TOKEN": "from your secret manager",
        "DATABASE_URL": "postgresql://mcp_readonly@localhost:5432/analytics",
        "GITHUB_TOKEN": "fine-grained, read-only, selected repos"
      }
    }
  }
}''',
    ),
  ],
  features: [
    'Notion search and page-to-Markdown tools (shared pages only)',
    'Read-only Postgres querying with row caps, timeouts and schema resources',
    'GitHub issues, pull requests and code search with a repo-scoped token',
    'Cross-source prompts (weekly status) and MCP resources',
    'Server-side secrets, input validation and structured audit logging',
    'stdio for local clients, Streamable HTTP for remote deployment',
  ],
  setup: [
    'uv sync',
    'cp .env.example .env   # NOTION_TOKEN, DATABASE_URL, GITHUB_TOKEN',
    'npx @modelcontextprotocol/inspector uv run mcp-suite',
    'uv run pytest',
    'Add examples/claude_desktop_config.json to your MCP client',
  ],
  envVars: {
    'NOTION_TOKEN': 'Internal integration token (share pages with it)',
    'DATABASE_URL': 'Connection string for a read-only role',
    'GITHUB_TOKEN': 'Fine-grained PAT limited to selected repos',
  },
  metrics: [
    EvalMetric('Correct tool selected', '≥ 95%', '40 scripted prompts in Claude Desktop'),
    EvalMetric('Write attempts blocked', '100%', 'red-team prompts asking for INSERT/DELETE'),
    EvalMetric('Tool p95 latency', '< 1.5 s', 'audit log timings'),
    EvalMetric('Unit test coverage', '≥ 80%', 'pytest --cov'),
  ],
  resumeBullets: [
    'Built a multi-tool MCP server suite in Python (FastMCP) connecting Claude and Cursor to Notion, PostgreSQL and GitHub over stdio and Streamable HTTP.',
    'Enforced least privilege with read-only database roles, repo-scoped tokens, input validation and output caps, blocking 100% of red-team write attempts.',
    'Shipped audit logging, 80%+ test coverage and documented client integrations, reaching 95%+ correct tool selection across 40 scripted tasks.',
  ],
  demoChecklist: [
    'Show the three connected tools in Claude Desktop\'s tool list',
    'Ask a question that needs Notion + Postgres + GitHub together',
    'Open the audit log to show each call with arguments and timings',
    'Ask the model to delete a table and show the refusal from the server',
    'Show the same server working remotely from Cursor',
  ],
);
