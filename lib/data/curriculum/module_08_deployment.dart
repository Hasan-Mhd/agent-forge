import 'models.dart';

const module08 = CurriculumModule(
  number: 8,
  id: 'm8',
  title: 'Deployment, Scaling & Monetization',
  tagline: 'Ship agents as real services — and turn the skill into income.',
  summary:
      'Package agents as FastAPI services with streaming and background queues, containerise and '
      'deploy them to Cloud Run, Railway, Render, Fly.io or AWS, then position, price and sell '
      'automation work — or land the job — with ROI math and case studies.',
  axis: SkillAxis.deployment,
  level: Level.advanced,
  outcomes: [
    'Expose agents over HTTP with SSE streaming, WebSockets and async job queues.',
    'Containerise securely and choose the right cloud platform for agent workloads.',
    'Price automation projects and retainers with a defensible ROI model.',
    'Present portfolio work as case studies that win clients and interviews.',
  ],
  lessons: [_l1, _l2, _l3],
);

// ---------------------------------------------------------------------------
const _l1 = Lesson(
  id: 'm8-l1',
  title: 'Packaging Agents as APIs',
  summary: 'FastAPI endpoints, SSE streaming, WebSockets, and Celery/Redis queues for long-running agent jobs.',
  minutes: 22,
  xp: 70,
  concept: r'''
## From notebook to service

Clients and frontends need a stable contract: authenticated HTTP endpoints with typed requests and responses. **FastAPI** is the default in the Python AI ecosystem — async, Pydantic-native and auto-documented (OpenAPI).

### Pick the interaction style per use case
| Pattern | When | Mechanism |
|---|---|---|
| **Request/response** | Fast tasks (< ~10 s): classify, extract, short answers | `POST /classify` → JSON |
| **Streaming (SSE)** | Chat UIs, long answers — show tokens as they arrive | `text/event-stream`, one-way server → client |
| **WebSockets** | Bidirectional, real-time: voice agents, user interrupts, live tool progress | persistent socket |
| **Async jobs** | Minutes-long agent runs: research, batch enrichment, report generation | `POST /jobs` → `202 {job_id}` → poll `GET /jobs/{id}` or webhook callback |

### Server-Sent Events
SSE is plain HTTP: the server keeps the response open and writes `data: ...\n\n` frames. It works through most proxies and load balancers, reconnects automatically in browsers (`EventSource`), and is how most LLM APIs stream. Send structured events (`token`, `tool_call`, `done`, `error`) so the UI can show progress. Disable proxy buffering (e.g. `X-Accel-Buffering: no` on Nginx).

### Background queues
Never run a 5-minute agent inside a web request: load balancers time out, deploys kill in-flight work, and retries duplicate it. Instead:
- Enqueue a job (**Celery**, RQ, Arq, Dramatiq — with **Redis** or RabbitMQ as broker), return a job id immediately.
- Workers run the agent with **timeouts, retries (for transient errors only), and `acks_late`** so a crashed worker's job is re-delivered.
- Persist status and results (Postgres/Redis); emit progress events; support **cancellation**.
- Make jobs **idempotent** with a client-provided idempotency key.
- Scale workers independently from the API.

### Production hygiene
- **Auth**: API keys or JWT per client/tenant; never expose provider keys to browsers.
- **Rate limits and budgets** per tenant.
- **Timeouts** on every outbound call (LLM, tools) and an overall deadline per request.
- **Health checks** (`/healthz` liveness, `/readyz` readiness that checks Redis/DB).
- **Structured logs + trace IDs** propagated from request to worker (Module 7).
- **Versioned API** (`/v1/...`) so prompt/agent changes don't break clients.
''',
  flow: FlowDiagram(
    title: 'API + workers for agent workloads',
    diagram: r'''
 client
   │ POST /v1/chat (SSE)   POST /v1/jobs
   ▼                          │
 ┌──────────── FastAPI ───────┴─────┐
 │ auth · rate limit · validation   │
 └──┬───────────────────────────┬───┘
    │ stream tokens             │ enqueue
    ▼                           ▼  → 202 {id}
 LLM (streaming)          Redis broker
                                │
                        ┌───────┴───────┐
                        ▼               ▼
                    worker 1  …    worker N
                    (agent run, timeouts,
                     retries, acks_late)
                        │
                        ▼
                 Postgres: job status,
                 results ◄─ GET /v1/jobs/{id}''',
  ),
  code: [
    CodeSample(
      title: 'FastAPI: SSE token streaming + async job endpoints',
      language: 'python',
      filename: 'app/main.py',
      code: r'''
import json
import anthropic
from celery.result import AsyncResult
from fastapi import Depends, FastAPI, Header, HTTPException
from fastapi.responses import StreamingResponse
from pydantic import BaseModel

from app.worker import celery_app, run_research

app = FastAPI(title="Agent API", version="1.0")
llm = anthropic.AsyncAnthropic()

def tenant(x_api_key: str = Header(...)) -> str:
    t = {"key_abc": "acme"}.get(x_api_key)       # look up in your DB
    if t is None:
        raise HTTPException(401, "invalid API key")
    return t

class ChatIn(BaseModel):
    message: str

@app.post("/v1/chat")
async def chat(body: ChatIn, t: str = Depends(tenant)):
    async def events():
        try:
            async with llm.messages.stream(
                model="claude-haiku-5-5", max_tokens=2048,
                messages=[{"role": "user", "content": body.message}],
            ) as stream:
                async for text in stream.text_stream:
                    yield f"event: token\ndata: {json.dumps({'text': text})}\n\n"
            yield "event: done\ndata: {}\n\n"
        except anthropic.APIError as exc:
            yield f"event: error\ndata: {json.dumps({'message': str(exc)})}\n\n"
    return StreamingResponse(events(), media_type="text/event-stream",
                             headers={"X-Accel-Buffering": "no"})

class JobIn(BaseModel):
    query: str
    idempotency_key: str

@app.post("/v1/jobs", status_code=202)
def create_job(body: JobIn, t: str = Depends(tenant)):
    task = run_research.apply_async(args=[t, body.query],
                                    task_id=f"{t}:{body.idempotency_key}")
    return {"job_id": task.id}

@app.get("/v1/jobs/{job_id}")
def job_status(job_id: str, t: str = Depends(tenant)):
    if not job_id.startswith(f"{t}:"):
        raise HTTPException(404)
    res = AsyncResult(job_id, app=celery_app)
    return {"status": res.status, "result": res.result if res.successful() else None}

@app.get("/healthz")
def health():
    return {"ok": True}
''',
    ),
    CodeSample(
      title: 'Celery worker with time limits and safe retries',
      language: 'python',
      filename: 'app/worker.py',
      code: r'''
from celery import Celery

celery_app = Celery("agents", broker="redis://redis:6379/0",
                    backend="redis://redis:6379/1")
celery_app.conf.update(task_acks_late=True,            # re-deliver if a worker dies
                       worker_prefetch_multiplier=1,   # fair dispatch for long jobs
                       result_expires=7 * 24 * 3600)

class TransientError(Exception):
    """Rate limits, timeouts, 5xx — safe to retry."""

@celery_app.task(bind=True, max_retries=3, soft_time_limit=540, time_limit=600)
def run_research(self, tenant: str, query: str) -> dict:
    try:
        report = research_agent(query, tenant=tenant)   # your LangGraph/PydanticAI agent
        return {"report": report}
    except TransientError as exc:
        raise self.retry(exc=exc, countdown=2 ** self.request.retries * 10)
''',
    ),
  ],
  pitfalls: [
    'Running multi-minute agent runs inside the HTTP request and hitting load-balancer timeouts.',
    'Streaming through a proxy that buffers responses, so tokens arrive all at once.',
    'Retrying every exception in workers, including validation errors that will never succeed.',
    'Shipping provider API keys to the frontend instead of proxying through your backend.',
    'No tenant scoping on job lookups, letting one client read another\'s results.',
  ],
  takeaways: [
    'Match the interface to the task: JSON, SSE, WebSockets or async jobs.',
    'SSE is the simplest way to stream tokens and progress events to UIs.',
    'Long agent runs belong in queues with timeouts, acks_late and idempotent job ids.',
    'Authenticate, rate-limit and budget per tenant; version your API.',
    'Health checks, timeouts and propagated trace IDs make services operable.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'A due-diligence agent takes 4–8 minutes. Which API design is right?',
      options: [
        'A synchronous POST that waits for the result',
        'POST /jobs returning 202 + job id, worker processes it, client polls or gets a webhook',
        'A GET request with a long timeout',
        'Run it in the browser',
      ],
      answer: 1,
      explanation: 'Long-running work belongs in a background queue with status polling or callbacks.',
    ),
    QuizQuestion(
      prompt: 'Your SSE chat works locally, but behind Nginx the whole answer appears at once. Likely cause?',
      options: [
        'The model stopped streaming',
        'Proxy response buffering; disable it (e.g. X-Accel-Buffering: no)',
        'SSE does not work over HTTP/1.1',
        'The browser blocks EventSource',
      ],
      answer: 1,
      explanation: 'Buffering proxies collect the response before forwarding it, defeating streaming.',
    ),
    QuizQuestion(
      prompt: 'Why set task_acks_late=True for agent jobs in Celery?',
      options: [
        'It makes tasks faster',
        'A job is only acknowledged after it finishes, so it is re-delivered if a worker crashes mid-run',
        'It disables retries',
        'It encrypts results',
      ],
      answer: 1,
      explanation: 'Late acknowledgement prevents losing jobs on worker failure — combine with idempotency to avoid double effects.',
    ),
  ],
);

// ---------------------------------------------------------------------------
const _l2 = Lesson(
  id: 'm8-l2',
  title: 'Dockerizing & Cloud Deployment',
  summary: 'Secure, small images with uv, and choosing between Cloud Run, Railway, Render, Fly.io and AWS.',
  minutes: 20,
  xp: 60,
  concept: r'''
## Containers make "works on my machine" irrelevant

### A good agent image
- **Multi-stage build**: install dependencies in a builder stage, copy only the virtualenv and code into a slim runtime image.
- **Fast, reproducible installs** with **uv** and a lockfile (`uv.lock`) — or pip with pinned hashes.
- **Non-root user**, no build tools or secrets in the final image, a `.dockerignore` that excludes `.env`, `.git`, data and notebooks.
- **12-factor config**: everything via environment variables; secrets injected at runtime from the platform's secret manager.
- `PYTHONUNBUFFERED=1` so logs stream; listen on `$PORT`; a health endpoint.
- Separate images or commands for **API** and **worker** processes from the same codebase.

### Choosing a platform
| Platform | Strengths | Watch out for |
|---|---|---|
| **Google Cloud Run** | Serverless containers, scale to zero, per-request billing, long request timeouts (up to 60 min), SSE/WebSockets, Secret Manager, jobs for batch | Cold starts (use min instances for latency-sensitive APIs); CPU only allocated during requests by default |
| **Railway / Render** | Easiest PaaS: git push deploys, managed Postgres/Redis, background workers, cron | Less control, cost at scale, regional options |
| **Fly.io** | Run containers close to users globally, volumes, private networking | More ops responsibility than classic PaaS |
| **AWS** | ECS Fargate / App Runner for containers, Lambda for short event handlers (15-min max), Bedrock for models, enterprise compliance | Complexity; Lambda limits for long agent runs |
| **GCP / Azure** | Vertex AI / Azure AI Foundry integration, data residency, enterprise procurement | Same complexity trade-offs |

Agent-specific requirements to check: **request timeout** (long streams), **WebSocket/SSE support**, **background workers**, **outbound network controls**, **secret management**, regions for **data residency**, and whether you need **GPUs** (only for self-hosted models — API-based agents run happily on CPU).

### Deployment pipeline
GitHub Actions: lint + unit tests + **eval suite** (Module 7) → build image → push to a registry → deploy to staging → smoke test → promote to production. Keep infrastructure as code (Terraform, Pulumi or platform config files) so a client's environment can be recreated.

### Cost and reliability
Scale-to-zero suits internal tools and low traffic; set **min instances** for customer-facing latency. Put LLM calls behind retries and fallbacks (Module 1), watch per-tenant budgets, and remember token spend usually dwarfs compute spend for API-based agents.
''',
  flow: FlowDiagram(
    title: 'Build → deploy pipeline',
    diagram: r'''
 git push
    │
    ▼
 GitHub Actions
  ├ lint + unit tests
  ├ eval suite (gate)
  ├ docker build (multi-stage, uv)
  └ push → registry
    │
    ▼
 staging deploy ─► smoke tests
    │ promote
    ▼
 ┌──────── production ────────┐
 │ API (min instances ≥ 1)    │
 │ workers (autoscale)        │
 │ Redis · Postgres · secrets │
 └────────────────────────────┘''',
  ),
  code: [
    CodeSample(
      title: 'Multi-stage Dockerfile with uv and a non-root user',
      language: 'dockerfile',
      filename: 'Dockerfile',
      code: r'''
FROM python:3.12-slim AS builder
COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /bin/
WORKDIR /app
ENV UV_COMPILE_BYTECODE=1 UV_LINK_MODE=copy
# Dependencies first for better layer caching
COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-install-project --no-dev
COPY . .
RUN uv sync --frozen --no-dev

FROM python:3.12-slim
RUN useradd --create-home --uid 10001 app
WORKDIR /app
COPY --from=builder --chown=app:app /app /app
ENV PATH="/app/.venv/bin:$PATH" \
    PYTHONUNBUFFERED=1 \
    PORT=8080
USER app
EXPOSE 8080
CMD ["sh", "-c", "uvicorn app.main:app --host 0.0.0.0 --port ${PORT}"]
''',
    ),
    CodeSample(
      title: 'Deploy to Cloud Run with secrets and warm instances',
      language: 'bash',
      code: r'''
# One-time: store the key in Secret Manager
printf '%s' "$ANTHROPIC_API_KEY" | gcloud secrets create anthropic-key --data-file=-

# Build from source and deploy the API
gcloud run deploy support-agent \
  --source . \
  --region europe-west1 \
  --min-instances 1 \
  --concurrency 40 \
  --timeout 900 \
  --set-secrets ANTHROPIC_API_KEY=anthropic-key:latest \
  --set-env-vars REDIS_URL=redis://10.0.0.3:6379/0 \
  --no-allow-unauthenticated

# Alternatives:  railway up   |   fly launch && fly deploy   |   render.yaml blueprint
''',
    ),
  ],
  pitfalls: [
    'Baking .env files or API keys into the image layers.',
    'Running as root with build tools in a multi-gigabyte runtime image.',
    'Deploying long-running agent jobs to Lambda-style functions with short time limits.',
    'Scale-to-zero on a customer-facing chat API, so the first user each morning waits through a cold start.',
    'No eval gate in CI, so a prompt change that breaks quality deploys automatically.',
  ],
  takeaways: [
    'Multi-stage, uv-locked, non-root, slim images with runtime-injected secrets.',
    'Run API and worker processes separately from one codebase.',
    'Pick platforms by timeouts, streaming support, workers, secrets and residency — not hype.',
    'CI/CD should run tests and evals before every deploy.',
    'Token spend usually dominates; compute choices are about latency and reliability.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'Where should an agent container get its ANTHROPIC_API_KEY?',
      options: [
        'COPY .env into the image',
        'Injected at runtime from the platform\'s secret manager as an environment variable',
        'Hard-coded in settings.py',
        'Passed in the request body by the frontend',
      ],
      answer: 1,
      explanation: 'Secrets must never be in image layers or source; inject them at runtime.',
    ),
    QuizQuestion(
      prompt: 'A customer-facing chat API on Cloud Run is slow on the first request after idle periods. Fix?',
      options: [
        'Use a bigger model',
        'Set min instances ≥ 1 to keep a warm instance',
        'Disable streaming',
        'Reduce concurrency to 1',
      ],
      answer: 1,
      explanation: 'Scale-to-zero causes cold starts; a minimum instance keeps latency predictable.',
    ),
    QuizQuestion(
      prompt: 'Why copy pyproject.toml and uv.lock before the rest of the source in the Dockerfile?',
      options: [
        'It is required by uv',
        'Dependency layers stay cached when only application code changes, speeding up builds',
        'It reduces runtime memory',
        'It encrypts dependencies',
      ],
      answer: 1,
      explanation: 'Docker caches layers; installing dependencies before copying frequently changing code avoids reinstalling on every build.',
    ),
  ],
);

// ---------------------------------------------------------------------------
const _l3 = Lesson(
  id: 'm8-l3',
  title: 'Freelancing, Agency & Job-Hunting Positioning',
  summary: 'Niches, offers, retainer pricing, ROI calculators, case-study storytelling and landing AI engineering roles.',
  minutes: 20,
  xp: 70,
  concept: r'''
## Selling outcomes, not "AI"

Clients don't buy agents; they buy **hours back, faster response times, more revenue and fewer errors**. Technical skill gets you in the room; business framing closes the deal.

### Position narrowly
"I build AI automations" competes with everyone. **Industry + painful process + measurable outcome** stands out: *"I cut inbound-lead response time to under 2 minutes for B2B SaaS teams"* or *"I automate claims intake for insurance brokers."* A niche gives you reusable templates, case studies that resonate and referral loops.

### A productised offer ladder
1. **Paid discovery / automation audit** (1–2 weeks): map processes, quantify time and cost, rank opportunities by ROI, deliver a roadmap. De-risks both sides.
2. **Build** (fixed scope, fixed price): one workflow or agent with **acceptance criteria defined as eval thresholds** ("≥ 95% correct triage on the 200-ticket test set", "p95 < 4 s").
3. **Retainer**: monitoring, maintenance, model and prompt upgrades, new automations each month, a monthly impact report. Recurring revenue is what turns freelancing into an agency.

### Pricing with ROI
Anchor on value, not hours:
`annual value = hours saved × loaded hourly cost + revenue uplift + error-cost avoided`
`annual cost = build fee + (retainer + LLM/platform run cost) × 12`
`ROI = (value − cost) / cost`, `payback months = build fee / monthly net benefit`.
A build that saves a team 60 hours/month at $45/hour is worth ~$32k/year; pricing it at $8–12k plus a retainer is an easy yes with a 3–4 month payback. Always state assumptions and measure them after launch.

### Case-study storytelling
Structure every portfolio piece as: **Client & problem** (with the cost of the status quo) → **Approach & architecture** (one diagram, key decisions and trade-offs) → **Results** (before/after metrics) → **What I'd do next** → a short **quote**. Pair with a **2-minute demo video**: problem, live run, the safety/HITL moment, the metrics dashboard.

### Landing the job
Titles to search: *AI Engineer, Applied AI Engineer, AI Automation Engineer, Agent Engineer, LLM Engineer, Forward-Deployed / Solutions Engineer (AI)*. Hiring managers look for:
- **Shipped projects** with READMEs, architecture diagrams, **evals and observability** — the strongest signal you're beyond tutorials.
- Fluency in trade-offs: workflow vs agent, cost vs quality, security controls.
- Communication: writing, demos, explaining ROI to non-engineers.
Publish what you learn (LinkedIn posts, short write-ups of each project), contribute to an open-source agent framework or MCP server, and prepare for system-design and take-home rounds (the Interview tab covers both).

### Protect yourself
Contracts should define scope, data access and handling, acceptance criteria, change-request pricing, IP ownership, and that model outputs are probabilistic — with HITL for high-risk actions. Charge for change requests; scope creep kills fixed-price margins.
''',
  flow: FlowDiagram(
    title: 'Agency flywheel',
    diagram: r'''
 niche positioning
        │
        ▼
 content + case studies ─► inbound leads
        │                       │
        │                       ▼
        │              paid automation audit
        │                       │ ROI roadmap
        │                       ▼
        │              fixed-scope build
        │              (eval-based acceptance)
        │                       │
        │                       ▼
        │              monthly retainer ──┐
        │                       │ metrics │
        └──── new case study ◄──┘         │
                    ▲   upsell next build ┘''',
  ),
  code: [
    CodeSample(
      title: 'ROI calculator for an automation proposal',
      language: 'python',
      filename: 'roi.py',
      code: r'''
from dataclasses import dataclass

@dataclass
class Proposal:
    hours_saved_per_month: float
    loaded_hourly_cost: float          # salary + overhead, not just wage
    monthly_revenue_uplift: float = 0.0
    monthly_error_cost_avoided: float = 0.0
    build_fee: float = 0.0
    monthly_retainer: float = 0.0
    monthly_run_cost: float = 0.0      # LLM tokens + platform + hosting

    def monthly_value(self) -> float:
        return (self.hours_saved_per_month * self.loaded_hourly_cost
                + self.monthly_revenue_uplift + self.monthly_error_cost_avoided)

    def monthly_net(self) -> float:
        return self.monthly_value() - self.monthly_retainer - self.monthly_run_cost

    def first_year_roi(self) -> float:
        cost = self.build_fee + 12 * (self.monthly_retainer + self.monthly_run_cost)
        return (12 * self.monthly_value() - cost) / cost

    def payback_months(self) -> float:
        net = self.monthly_net()
        return float("inf") if net <= 0 else self.build_fee / net

lead_response = Proposal(hours_saved_per_month=60, loaded_hourly_cost=45,
                         monthly_revenue_uplift=1500, build_fee=9000,
                         monthly_retainer=1200, monthly_run_cost=180)
print(f"Monthly value:  ${lead_response.monthly_value():,.0f}")      # $4,200
print(f"First-year ROI: {lead_response.first_year_roi():.0%}")       # ~97%
print(f"Payback:        {lead_response.payback_months():.1f} months") # ~3.2
''',
    ),
    CodeSample(
      title: 'Case-study template',
      language: 'markdown',
      filename: 'case-study.md',
      code: r'''
# Cutting B2B lead response time from 9 hours to 2 minutes

**Client:** 40-person SaaS company · **Timeline:** 3 weeks · **Stack:** n8n, Claude, HubSpot, Slack

## Problem
Inbound demo requests waited 9 h on average; ~30% of leads went cold. SDRs spent
60 h/month on manual research and first replies.

## Approach
- Webhook intake → LLM enrichment with schema-validated scoring (1–5)
- HubSpot upsert + deduplication · Slack approval (HITL) for every outbound email
- Eval suite: 200 historical leads, 96% scoring agreement with senior SDRs

## Architecture
![architecture](docs/architecture.png)

## Results (first 60 days)
| Metric | Before | After |
|---|---|---|
| Median response time | 9 h | 2 min |
| Lead → meeting rate | 11% | 17% |
| SDR hours on research | 60/mo | 8/mo |

## What's next
Multi-touch follow-up sequences and calendar booking inside the agent.

> "We answer leads before competitors open the email." — Head of Sales
''',
    ),
  ],
  pitfalls: [
    'Positioning as a generalist "AI developer" and competing on hourly price.',
    'Fixed-price builds without eval-based acceptance criteria, leading to endless "it\'s not accurate enough" revisions.',
    'Quoting ROI with unrealistic assumptions and never measuring results after launch.',
    'Portfolio projects with no README, diagram, evals or demo — they read as tutorials.',
    'No change-request clause, letting scope creep erase margins.',
  ],
  takeaways: [
    'Sell measurable outcomes in a specific niche, not "AI".',
    'Offer ladder: paid audit → fixed-scope build → recurring retainer.',
    'Price from an explicit ROI model and payback period; verify it post-launch.',
    'Case studies: problem → approach → architecture → metrics → quote, plus a 2-minute demo.',
    'For jobs, shipped projects with evals and observability beat certificates.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'An automation saves 40 h/month at a \$50 loaded hourly cost; retainer + run costs are \$900/month; build fee \$6,000. Payback period?',
      options: ['2 months', '5.5 months', '12 months', 'Never'],
      answer: 1,
      explanation: 'Monthly value \$2,000 − \$900 costs = \$1,100 net; \$6,000 ÷ \$1,100 ≈ 5.5 months.',
    ),
    QuizQuestion(
      prompt: 'What is the best way to define "done" in a fixed-price AI build?',
      options: [
        '"The client is happy"',
        'Eval-based acceptance criteria on an agreed test set (accuracy, latency thresholds)',
        'Number of prompts written',
        'Hours worked',
      ],
      answer: 1,
      explanation: 'Measurable acceptance criteria prevent endless subjective revisions on probabilistic systems.',
    ),
    QuizQuestion(
      prompt: 'Which portfolio signal impresses AI engineering hiring managers most?',
      options: [
        'A list of online course certificates',
        'Shipped projects with READMEs, architecture diagrams, eval results and observability',
        'A chatbot built from a tutorial',
        'A long list of frameworks on the CV',
      ],
      answer: 1,
      explanation: 'Evidence of production thinking — evals, tracing, trade-offs — separates engineers from tutorial followers.',
    ),
  ],
);
