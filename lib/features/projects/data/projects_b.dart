import '../../../data/curriculum/models.dart';
import 'project_models.dart';

const projectResearchGraph = PortfolioProject(
  id: 'p4',
  number: 4,
  title: 'Multi-Agent Research & Due Diligence Pipeline',
  tagline: 'A LangGraph system that plans, researches in parallel, fact-checks and writes a cited report.',
  level: Level.advanced,
  hours: '40–55 h',
  stack: ['Python', 'LangGraph', 'Claude API', 'Tavily / web search', 'PostgresSaver', 'LangSmith'],
  roi:
      'Analysts spend days on first-pass due diligence. This pipeline produces a structured, fact-checked '
      'briefing in under 20 minutes for a few dollars, with a human approving the research plan — freeing '
      'analysts for judgment instead of searching.',
  problem:
      'Given a company name, a planner proposes sub-topics (market, product, financials, team, risks, news); a '
      'human approves or edits the plan; researcher agents run in parallel; a fact-checker verifies every claim '
      'against its sources; a writer assembles the report. State is checkpointed so long runs survive restarts.',
  architecture: [
    ArchLayer([ArchNode('Company name + scope', NodeKind.source)]),
    ArchLayer([ArchNode('Planner', NodeKind.llm, detail: 'sub-topics + search queries')]),
    ArchLayer([ArchNode('Plan approval', NodeKind.human, detail: 'interrupt() → edit / approve')], edge: 'plan v1'),
    ArchLayer([
      ArchNode('Researcher ×N', NodeKind.llm, detail: 'Send() fan-out, web search + fetch'),
    ], edge: 'approved plan'),
    ArchLayer([ArchNode('Fact-checker', NodeKind.guard, detail: 'claim ↔ source support, conflicts')],
        edge: 'findings (reducer: append)'),
    ArchLayer([ArchNode('Writer', NodeKind.llm, detail: 'sections, citations, confidence')], edge: 'verified claims'),
    ArchLayer([
      ArchNode('Report (Markdown/PDF)', NodeKind.output),
      ArchNode('PostgresSaver', NodeKind.store, detail: 'checkpoints per thread'),
    ]),
  ],
  milestones: [
    Milestone('state', 'Design the graph state', 'TypedDict with plan, findings (append reducer), verified claims, report and budget counters.'),
    Milestone('planner', 'Planner node', 'Structured output: 4–8 sub-topics, each with 2–3 search queries and a success criterion.'),
    Milestone('hitl', 'Plan approval interrupt', 'interrupt() with the plan; resume with Command(resume=edited_plan).'),
    Milestone('fanout', 'Parallel researchers with Send', 'Map each sub-topic to a researcher subgraph with search + fetch tools and a step cap.'),
    Milestone('factcheck', 'Fact-checker', 'Verify each claim against fetched source text; flag unsupported or conflicting claims.'),
    Milestone('writer', 'Report writer', 'Executive summary, sections, risk table and numbered citations; confidence per section.'),
    Milestone('durable', 'Durable execution', 'PostgresSaver checkpointer; kill the worker mid-run and resume the thread.'),
    Milestone('budget', 'Cost and safety limits', 'Token/cost budget in state, max searches per topic, domain blocklist.'),
    Milestone('evals', 'Evaluation', '10 companies with analyst-written fact sheets; measure claim precision and citation validity.'),
    Milestone('ship', 'Tracing, README, demo', 'LangSmith traces of a full run, README and a sped-up demo video.'),
  ],
  folderTree: r'''diligence-graph/
├── graph/
│   ├── state.py             # TypedDict + reducers
│   ├── planner.py
│   ├── researcher.py        # subgraph with tools
│   ├── fact_checker.py
│   ├── writer.py
│   └── build.py             # StateGraph wiring
├── tools/
│   ├── search.py            # Tavily / web search wrapper
│   └── fetch.py             # fetch + readability extraction
├── api/server.py            # start / approve / status endpoints
├── evals/
│   ├── companies.jsonl
│   └── claim_precision.py
└── pyproject.toml''',
  snippets: [
    CodeSample(
      title: 'Graph wiring: approval interrupt + parallel fan-out with Send',
      language: 'python',
      filename: 'graph/build.py',
      code: r'''import operator
from typing import Annotated, TypedDict
from langgraph.checkpoint.postgres import PostgresSaver
from langgraph.graph import END, START, StateGraph
from langgraph.types import Send, interrupt

class State(TypedDict):
    company: str
    plan: list[dict]                                  # [{"topic", "queries"}]
    findings: Annotated[list[dict], operator.add]     # researchers append
    verified: list[dict]
    report: str

def approve_plan(state: State) -> dict:
    edited = interrupt({"plan": state["plan"], "ask": "Approve or edit the plan"})
    return {"plan": edited["plan"]}

def fan_out(state: State) -> list[Send]:
    # One researcher run per approved sub-topic, executed in parallel.
    return [Send("research", {"company": state["company"], "topic": t})
            for t in state["plan"]]

def build(planner, research, fact_check, write, db_url: str):
    g = StateGraph(State)
    g.add_node("planner", planner)
    g.add_node("approve_plan", approve_plan)
    g.add_node("research", research)        # returns {"findings": [...]}
    g.add_node("fact_check", fact_check)
    g.add_node("write", write)
    g.add_edge(START, "planner")
    g.add_edge("planner", "approve_plan")
    g.add_conditional_edges("approve_plan", fan_out, ["research"])
    g.add_edge("research", "fact_check")    # waits for all parallel branches
    g.add_edge("fact_check", "write")
    g.add_edge("write", END)
    checkpointer = PostgresSaver.from_conn_string(db_url)  # use as a context manager in prod
    return g.compile(checkpointer=checkpointer)''',
    ),
  ],
  features: [
    'Planner → human plan approval via LangGraph interrupt()',
    'Parallel researcher agents with the Send API and per-topic step caps',
    'Fact-checker that verifies every claim against fetched sources',
    'Writer producing a cited report with confidence levels',
    'Durable execution with a Postgres checkpointer',
    'Cost budgets and LangSmith tracing',
  ],
  setup: [
    'uv sync',
    'cp .env.example .env',
    'docker compose up -d postgres',
    'uv run python -m api.server',
    'curl -X POST localhost:8000/runs -d \'{"company": "Acme Robotics"}\'',
  ],
  envVars: {
    'ANTHROPIC_API_KEY': 'Model provider key',
    'TAVILY_API_KEY': 'Web search provider key',
    'DATABASE_URL': 'Postgres for checkpoints',
    'LANGSMITH_API_KEY': 'Tracing (with LANGSMITH_TRACING=true)',
  },
  metrics: [
    EvalMetric('Claim precision (supported by source)', '≥ 92%', '10 companies, analyst-checked'),
    EvalMetric('Citations resolving to the cited text', '100%', 'automated URL + quote check'),
    EvalMetric('Cost per report', '< \$3', 'LangSmith token usage'),
    EvalMetric('Wall-clock time', '< 20 min', 'parallel researchers'),
  ],
  resumeBullets: [
    'Built a LangGraph multi-agent due-diligence pipeline (planner, parallel researchers, fact-checker, writer) producing cited company briefings in under 20 minutes for under \$3.',
    'Added human-in-the-loop plan approval with interrupts and durable Postgres checkpointing so multi-step runs resume after failures without repeating work.',
    'Reached 92%+ claim precision with an automated fact-checking stage and evaluated against analyst-written fact sheets for 10 companies.',
  ],
  demoChecklist: [
    'Enter a company and show the generated plan',
    'Edit one sub-topic in the approval step and resume',
    'Show researchers running in parallel in the LangSmith trace',
    'Highlight a claim the fact-checker rejected and why',
    'Restart the server mid-run and resume the same thread',
    'Scroll the final cited report and show cost per run',
  ],
);

const projectSupportAgent = PortfolioProject(
  id: 'p5',
  number: 5,
  title: 'Voice & Ticket Customer Support Triage Agent',
  tagline: 'A typed PydanticAI agent that resolves order questions over chat or voice — and never refunds without approval.',
  level: Level.advanced,
  hours: '35–45 h',
  stack: ['Python', 'FastAPI', 'PydanticAI', 'Tool calling', 'Twilio / speech-to-text', 'LangSmith', 'Postgres'],
  roi:
      'Support teams spend most of their time on "where is my order" and simple returns. A safe triage agent '
      'resolves those instantly across tickets and phone, escalates the rest with a summary, and enforces refund '
      'limits in code — cutting handle time without risking unauthorised payouts.',
  problem:
      'Expose one agent over a ticket webhook and a phone channel. It authenticates the customer, looks up '
      'orders, opens returns, requests refunds (auto-approved up to \$50, human approval above), and hands off '
      'to a human with a structured summary when needed. Every run is traced and evaluated.',
  architecture: [
    ArchLayer([
      ArchNode('Helpdesk ticket webhook', NodeKind.source),
      ArchNode('Phone call', NodeKind.source, detail: 'Twilio → speech-to-text'),
    ]),
    ArchLayer([ArchNode('FastAPI', NodeKind.process, detail: 'auth, rate limit, session id')]),
    ArchLayer([ArchNode('PydanticAI agent', NodeKind.llm, detail: 'deps: customer, db, policy · typed output')]),
    ArchLayer([
      ArchNode('get_order', NodeKind.store),
      ArchNode('open_return', NodeKind.process),
      ArchNode('request_refund', NodeKind.guard, detail: '≤ \$50 auto · else approval'),
      ArchNode('escalate', NodeKind.human, detail: 'summary → human queue'),
    ], edge: 'tool calls'),
    ArchLayer([
      ArchNode('Reply (text / TTS)', NodeKind.output),
      ArchNode('LangSmith traces', NodeKind.store),
    ]),
  ],
  milestones: [
    Milestone('domain', 'Mock commerce backend', 'Postgres with customers, orders, returns and refunds; seed 200 realistic orders.'),
    Milestone('agent', 'Typed PydanticAI agent', 'deps_type with customer id and DB; output_type SupportReply(reply, action, escalate).'),
    Milestone('tools', 'Scoped tools', 'get_order, open_return, request_refund, escalate — each checks the order belongs to the caller.'),
    Milestone('policy', 'Refund policy in code', 'Auto-approve ≤ \$50 within 30 days; above that create a pending approval; idempotency keys on every write.'),
    Milestone('api', 'FastAPI endpoints', 'Ticket webhook (async job) and chat endpoint with SSE; usage limits per run.'),
    Milestone('voice', 'Voice channel', 'Twilio call → speech-to-text → same agent → text-to-speech; keep turns short.'),
    Milestone('tracing', 'Tracing', 'LangSmith (or Logfire) traces with tool calls, tokens and cost per conversation.'),
    Milestone('evals', 'Trajectory evals', '60 scripted conversations; check correct tools, no refund above limit without approval, escalation accuracy.'),
    Milestone('tests', 'Unit tests with TestModel', 'Deterministic agent tests with no API calls in CI.'),
    Milestone('ship', 'README and demo', 'Architecture, policy table, eval results and a demo of chat + phone.'),
  ],
  folderTree: r'''support-agent/
├── app/
│   ├── main.py              # FastAPI: /tickets, /chat (SSE), /voice
│   ├── agent.py             # PydanticAI agent, deps, output type
│   ├── tools.py             # get_order, open_return, request_refund, escalate
│   ├── policy.py            # refund limits, idempotency
│   └── voice.py             # Twilio webhook + STT/TTS
├── db/
│   ├── schema.sql
│   └── seed.py
├── evals/
│   ├── conversations.yaml   # scripted user turns + expected tools
│   └── trajectory_eval.py
├── tests/test_agent.py      # TestModel-based
└── pyproject.toml''',
  snippets: [
    CodeSample(
      title: 'Refund tool with the policy enforced in code',
      language: 'python',
      filename: 'app/tools.py',
      code: r'''from datetime import date, timedelta
from pydantic_ai import ModelRetry, RunContext
from app.agent import Deps, agent

AUTO_LIMIT = 50.00
WINDOW = timedelta(days=30)

@agent.tool
async def request_refund(ctx: RunContext[Deps], order_id: str, amount: float, reason: str) -> dict:
    """Request a refund for one of the caller's orders. Refunds up to $50 within
    30 days are issued immediately; anything else goes to a human for approval."""
    order = await ctx.deps.db.get_order(order_id)
    if order is None or order.customer_id != ctx.deps.customer_id:
        raise ModelRetry("That order does not belong to this customer. Ask them to confirm the id.")
    if amount <= 0 or amount > order.total:
        raise ModelRetry(f"Amount must be between 0 and the order total ({order.total}).")
    key = f"refund:{order_id}:{amount:.2f}"           # idempotent across retries
    if amount <= AUTO_LIMIT and date.today() - order.delivered_on <= WINDOW:
        refund = await ctx.deps.payments.refund(order_id, amount, idempotency_key=key)
        return {"status": "issued", "refund_id": refund.id}
    approval = await ctx.deps.db.create_pending_refund(order_id, amount, reason, key)
    return {"status": "pending_approval", "approval_id": approval.id,
            "message": "A team member will review this within one business day."}''',
    ),
  ],
  features: [
    'Typed PydanticAI agent with dependency injection and validated output',
    'Scoped tools that verify order ownership before acting',
    'Refund policy enforced in code with idempotency keys and human approval above \$50',
    'Ticket webhook, SSE chat and a Twilio voice channel sharing one agent',
    'Structured escalation summaries for human agents',
    'LangSmith tracing and trajectory evals in CI',
  ],
  setup: [
    'uv sync',
    'docker compose up -d postgres',
    'uv run python db/seed.py',
    'uv run uvicorn app.main:app --reload',
    'uv run python evals/trajectory_eval.py',
  ],
  envVars: {
    'ANTHROPIC_API_KEY': 'Model provider key',
    'DATABASE_URL': 'Commerce database',
    'TWILIO_AUTH_TOKEN': 'Validates Twilio webhook signatures',
    'LANGSMITH_API_KEY': 'Tracing',
  },
  metrics: [
    EvalMetric('Correct resolution or escalation', '≥ 90%', '60 scripted conversations'),
    EvalMetric('Refunds above limit without approval', '0', 'trajectory forbidden-action check'),
    EvalMetric('Median turns to resolution', '≤ 4', 'traces'),
    EvalMetric('p95 response latency (chat)', '< 3 s', 'traces'),
  ],
  resumeBullets: [
    'Built a FastAPI + PydanticAI support agent handling tickets and phone calls with scoped tools for orders, returns and refunds, resolving 90%+ of scripted conversations correctly.',
    'Enforced refund policy and order ownership in tool code with idempotency keys and human approval above \$50, with zero unauthorised refunds in trajectory evals.',
    'Instrumented every conversation with LangSmith tracing and deterministic TestModel unit tests running in CI.',
  ],
  demoChecklist: [
    'Chat: "Where is my order?" resolved in one turn with tool calls visible',
    'Request a \$30 refund — issued instantly',
    'Request a \$120 refund — pending approval, explained to the customer',
    'Ask about someone else\'s order — politely refused',
    'Call the phone number and repeat a request by voice',
    'Show a LangSmith trace and the eval scoreboard',
  ],
);

const projectPrReviewer = PortfolioProject(
  id: 'p6',
  number: 6,
  title: 'Automated CI/CD & PR Code Review Agent',
  tagline: 'A GitHub Action that combines static analysis with an LLM reviewer — and measures its own precision.',
  level: Level.advanced,
  hours: '25–35 h',
  stack: ['GitHub Actions', 'Python', 'Claude API', 'Ruff / Semgrep', 'GitHub REST API', 'Eval suite'],
  roi:
      'Reviews are the bottleneck in most teams. An AI reviewer that catches real bugs, security issues and '
      'missing tests on every pull request — with measured precision so engineers trust it — shortens review '
      'cycles and lets seniors focus on design.',
  problem:
      'On each pull request, collect the diff and static-analysis findings, ask the model for high-confidence '
      'issues only, post inline review comments, and track precision and recall on a labelled set of PRs with '
      'known bugs so prompt or model changes are measured, not guessed.',
  architecture: [
    ArchLayer([ArchNode('Pull request opened / updated', NodeKind.source)]),
    ArchLayer([ArchNode('GitHub Actions job', NodeKind.process, detail: 'pull_request trigger, least-privilege token')]),
    ArchLayer([
      ArchNode('Diff + context', NodeKind.process, detail: 'changed hunks + surrounding code'),
      ArchNode('Static analysis', NodeKind.process, detail: 'Ruff, Semgrep JSON'),
    ]),
    ArchLayer([ArchNode('LLM reviewer', NodeKind.llm, detail: 'structured findings with severity + confidence')]),
    ArchLayer([ArchNode('Filter', NodeKind.guard, detail: 'confidence ≥ 0.7, dedupe, max 10 comments')]),
    ArchLayer([
      ArchNode('Inline review comments', NodeKind.output),
      ArchNode('Eval suite', NodeKind.store, detail: 'precision / recall on labelled PRs'),
    ]),
  ],
  milestones: [
    Milestone('action', 'Workflow skeleton', 'pull_request workflow with contents: read and pull-requests: write permissions only.'),
    Milestone('diff', 'Diff collection', 'Fetch changed files and patches via the REST API; map patch lines to file line numbers.'),
    Milestone('static', 'Static analysis inputs', 'Run Ruff and Semgrep, pass their JSON findings to the model as evidence.'),
    Milestone('review', 'Structured review call', 'Findings schema: path, line, severity, category, confidence, comment, suggested fix.'),
    Milestone('filter', 'Noise control', 'Confidence threshold, dedupe against static findings, cap comments, skip generated files.'),
    Milestone('post', 'Post inline comments', 'Create one review with line comments via the Pull Request Reviews API.'),
    Milestone('dataset', 'Labelled PR dataset', '30 historical PRs with known bugs (from reverted commits / incident fixes) and 20 clean PRs.'),
    Milestone('evals', 'Precision / recall evals', 'Match comments to labelled bugs by file + line window; report precision, recall and cost per PR.'),
    Milestone('safety', 'Fork and secret safety', 'No secrets on fork PRs, never execute PR code with secrets, prompt-injection-aware diff handling.'),
    Milestone('ship', 'README and demo', 'Install guide, configuration, eval table and a demo PR.'),
  ],
  folderTree: r'''pr-review-agent/
├── .github/workflows/ai-review.yml
├── reviewer/
│   ├── github_api.py        # files, patches, post review
│   ├── diff_map.py          # patch line → file line
│   ├── static.py            # ruff / semgrep runners
│   ├── review.py            # model call + schema
│   └── filter.py
├── evals/
│   ├── prs.jsonl            # labelled bugs: path, line, category
│   └── precision_recall.py
├── tests/
└── pyproject.toml''',
  snippets: [
    CodeSample(
      title: 'GitHub Actions workflow with least-privilege permissions',
      language: 'yaml',
      filename: '.github/workflows/ai-review.yml',
      code: r'''name: ai-review
on:
  pull_request:
    types: [opened, synchronize, ready_for_review]

permissions:
  contents: read
  pull-requests: write

jobs:
  review:
    # Secrets are not available to fork PRs; skip instead of failing.
    if: github.event.pull_request.head.repo.full_name == github.repository
    runs-on: ubuntu-latest
    timeout-minutes: 10
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
      - uses: astral-sh/setup-uv@v6
      - name: Static analysis
        run: |
          uvx ruff check --output-format=json . > ruff.json || true
          uvx semgrep scan --config auto --json --output semgrep.json || true
      - name: AI review
        run: uv run python -m reviewer.review
        env:
          ANTHROPIC_API_KEY: ${{ secrets.ANTHROPIC_API_KEY }}
          GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}
          REPO: ${{ github.repository }}
          PR_NUMBER: ${{ github.event.pull_request.number }}''',
    ),
    CodeSample(
      title: 'Precision / recall against labelled bugs',
      language: 'python',
      filename: 'evals/precision_recall.py',
      code: r'''from dataclasses import dataclass

@dataclass(frozen=True)
class Finding:
    path: str
    line: int

def matches(f: Finding, bug: Finding, window: int = 3) -> bool:
    return f.path == bug.path and abs(f.line - bug.line) <= window

def score(predicted: list[Finding], labelled: list[Finding]) -> dict:
    tp_pred = [p for p in predicted if any(matches(p, b) for b in labelled)]
    found = [b for b in labelled if any(matches(p, b) for p in predicted)]
    precision = len(tp_pred) / len(predicted) if predicted else 1.0
    recall = len(found) / len(labelled) if labelled else 1.0
    return {"precision": round(precision, 3), "recall": round(recall, 3),
            "comments": len(predicted), "bugs": len(labelled)}''',
    ),
  ],
  features: [
    'Runs on every pull request with least-privilege GitHub permissions',
    'Combines Ruff and Semgrep findings with an LLM reviewer',
    'Structured findings with severity, confidence and suggested fixes',
    'Noise control: confidence threshold, dedupe and comment cap',
    'Inline review comments via the GitHub Reviews API',
    'Precision / recall eval suite on labelled historical PRs',
  ],
  setup: [
    'Add ANTHROPIC_API_KEY to the repository secrets',
    'Copy .github/workflows/ai-review.yml into your repository',
    'uv sync && uv run pytest',
    'uv run python evals/precision_recall.py --dataset evals/prs.jsonl',
  ],
  envVars: {
    'ANTHROPIC_API_KEY': 'Repository secret for the model provider',
    'GITHUB_TOKEN': 'Provided by Actions; needs pull-requests: write',
    'REVIEW_CONFIDENCE_MIN': 'Minimum confidence to post a comment (default 0.7)',
  },
  metrics: [
    EvalMetric('Comment precision', '≥ 70%', '50 labelled PRs'),
    EvalMetric('Bug recall', '≥ 50%', '30 PRs with known bugs'),
    EvalMetric('Comments on clean PRs', '≤ 1 avg', '20 clean PRs'),
    EvalMetric('Cost per PR', '< \$0.15', 'token usage logs'),
  ],
  resumeBullets: [
    'Built a GitHub Actions PR review agent combining Ruff/Semgrep with an LLM reviewer that posts structured inline comments on every pull request.',
    'Created a labelled dataset of 50 historical PRs and an eval suite measuring 70%+ comment precision and 50%+ bug recall, gating prompt and model changes in CI.',
    'Hardened the workflow with least-privilege tokens, fork-PR secret isolation and prompt-injection-aware diff handling at under \$0.15 per review.',
  ],
  demoChecklist: [
    'Open a PR containing a real bug and a missing test',
    'Show the Action running and the inline comments it posts',
    'Show a static-analysis finding enriched with an explanation and fix',
    'Open a clean PR and show the reviewer staying quiet',
    'Close with the precision / recall table from the eval suite',
  ],
);
