import 'models.dart';

const module02 = CurriculumModule(
  number: 2,
  id: 'm2',
  title: 'No-Code & Low-Code AI Automation',
  tagline: 'Ship business automations fast with n8n, Make and Zapier — and know when to drop to code.',
  summary:
      'Learn the anatomy of a production workflow (triggers, routers, error paths, idempotency), '
      'self-host n8n with queue-mode workers and AI Agent nodes, compare Make and Zapier economics, '
      'and integrate the SaaS tools every client runs on.',
  axis: SkillAxis.automation,
  level: Level.beginner,
  outcomes: [
    'Design workflows with explicit error handling, retries and idempotency.',
    'Run n8n in production on Docker with Postgres, Redis queue mode and workers.',
    'Pick n8n, Make, Zapier or code for a job and estimate monthly platform cost.',
    'Integrate Slack, Gmail, Notion, HubSpot, Airtable, Sheets and Stripe safely.',
  ],
  lessons: [_l1, _l2, _l3, _l4],
);

// ---------------------------------------------------------------------------
const _l1 = Lesson(
  id: 'm2-l1',
  title: 'Workflow Automation Architecture',
  summary: 'Triggers, actions, routers, error handlers and idempotency — the building blocks of reliable automations.',
  minutes: 16,
  xp: 50,
  concept: r'''
## Anatomy of a workflow

Every automation platform — n8n, Make, Zapier, Power Automate, or your own Python — uses the same primitives:

- **Trigger** — what starts a run: a **webhook** (push, real-time), a **schedule** (cron), a **polling** check ("new rows since last run?"), or an app event (new email, form submission). Prefer webhooks: cheaper and faster than polling.
- **Actions** — steps that read or write external systems (HTTP calls, CRM updates, LLM calls).
- **Transforms** — reshape data between steps (map fields, format dates, split names).
- **Routers / switches / filters** — branch on data: route `intent == "refund"` one way and everything else another. Filter *early* so you don't pay for steps on irrelevant items.
- **Loops / batching** — iterate over items; aggregate them back for bulk API calls.
- **Error handlers** — what happens when a step fails: retry, fallback branch, alert, or park the item in a dead-letter store for manual replay.

### Where AI fits
An LLM is just another action — usually a **classifier** ("which queue?"), an **extractor** ("pull company, budget and intent"), or a **generator** ("draft the reply"). Keep it boxed: structured output in, deterministic routing out. The workflow stays debuggable because the LLM only fills in a well-defined slot.

### Reliability properties to design for
1. **Idempotency** — running the same input twice must not double-act (two invoices, two emails). Derive a stable key (e.g. `sha256(source + external_id)`), check-and-set it in a store before side effects.
2. **Retries with backoff** for transient failures; *no* retries for validation errors.
3. **Partial failure** — if step 4 of 6 fails, can you resume from step 4? Persist intermediate results or design steps to be safely re-runnable.
4. **Error workflows** — a central handler that receives failure context (workflow, node, input, error), posts to Slack and logs to a table.
5. **Observability** — every run gets an ID you can search; log inputs/outputs of LLM steps (redacted) to debug quality issues later.
6. **Human-in-the-loop gates** — for irreversible or high-value actions, pause for approval (Slack button, email link) before acting.

### Sync vs async
If a caller waits for the result (a form expecting a reply), respond within seconds and push slow work (LLM chains, enrichment) to a background path, then notify. Long synchronous webhooks time out and get retried — creating duplicates.
''',
  flow: FlowDiagram(
    title: 'Reliable lead-intake workflow',
    diagram: r'''
 [Webhook: form]   (trigger)
        │
        ▼
 idempotency check ── seen ──► stop
        │ new
        ▼
 LLM extract → Lead{intent,score}
        │
   ┌────┴─────── router ──────┐
   ▼ score ≥ 4     ▼ 2–3      ▼ spam
 Slack HITL      CRM nurture  archive
   │ approve
   ▼
 CRM deal + email
        │ any failure
        ▼
 Error workflow → Slack alert + DLQ''',
  ),
  code: [
    CodeSample(
      title: 'Idempotency guard with Redis (works behind any platform)',
      language: 'python',
      filename: 'idempotency.py',
      code: r'''
import hashlib
import json
import redis

r = redis.Redis.from_url("redis://localhost:6379/0")

def idempotency_key(source: str, payload: dict) -> str:
    # Use the provider's stable id when it exists; fall back to a content hash.
    external_id = payload.get("id") or json.dumps(payload, sort_keys=True)
    return "idem:" + hashlib.sha256(f"{source}:{external_id}".encode()).hexdigest()

def run_once(source: str, payload: dict, action) -> str:
    key = idempotency_key(source, payload)
    # SET NX is atomic: only the first caller wins, even across workers.
    if not r.set(key, "processing", nx=True, ex=7 * 24 * 3600):
        return "duplicate-skipped"
    try:
        action(payload)
        r.set(key, "done", ex=7 * 24 * 3600)
        return "processed"
    except Exception:
        r.delete(key)   # allow a retry to try again
        raise
''',
      note: 'n8n, Make and Zapier can call this as an HTTP step, or use their own data-store nodes for the same check-and-set.',
    ),
  ],
  pitfalls: [
    'Polling every minute when the source supports webhooks — slower and far more expensive.',
    'Filtering at the end of a workflow, paying for every step on items you discard.',
    'No error path: failures vanish silently and you discover them from an angry client.',
    'Letting the LLM decide control flow in free text instead of returning an enum the router can branch on.',
    'Long synchronous webhook responses that time out and trigger duplicate deliveries.',
  ],
  takeaways: [
    'All platforms share triggers, actions, transforms, routers, loops and error handlers.',
    'Box the LLM into a single classify/extract/generate slot with structured output.',
    'Design for idempotency, retries, partial failure and a central error workflow from day one.',
    'Gate irreversible actions behind human approval.',
    'Ack fast, process slow work asynchronously.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'A form webhook sometimes fires twice for the same submission. What prevents two CRM deals?',
      options: [
        'Add a 5-second delay node',
        'An idempotency check on a stable key before creating the deal',
        'Switch the trigger to polling',
        'Lower the LLM temperature',
      ],
      answer: 1,
      explanation: 'A check-and-set on a stable key (submission id or content hash) makes the side effect run at most once.',
    ),
    QuizQuestion(
      prompt: 'Where should a filter that drops 70% of incoming items go?',
      options: [
        'As early as possible, right after the trigger',
        'After the LLM step, so the model can decide',
        'At the very end, before the final action',
        'In a separate workflow',
      ],
      answer: 0,
      explanation: 'Filtering early avoids paying (operations, tokens, latency) for steps on items that will be discarded.',
    ),
    QuizQuestion(
      prompt: 'What is the main job of a central error workflow?',
      options: [
        'Automatically fix the failing node',
        'Receive failure context, alert humans and record the item for replay',
        'Retry every failure forever',
        'Disable the failing workflow',
      ],
      answer: 1,
      explanation: 'It turns silent failures into visible, actionable ones with enough context to replay the item.',
    ),
  ],
);

// ---------------------------------------------------------------------------
const _l2 = Lesson(
  id: 'm2-l2',
  title: 'n8n Deep Dive: Self-Hosting, AI Agents & Code Nodes',
  summary: 'Production n8n on Docker with queue mode, the AI Agent node, Code nodes and webhook patterns.',
  minutes: 24,
  xp: 70,
  concept: r'''
## Why n8n for AI automation

n8n is a source-available, node-based workflow tool you can **self-host** — no per-task fees, your data stays on your servers, and you can drop into JavaScript or Python whenever the visual nodes run out. It has first-class LangChain-based AI nodes, which makes it the default low-code tool for AI automation agencies.

### Production deployment
The single-container quick start uses SQLite and runs everything in one process. For production:
- **Postgres** as the database (`DB_TYPE=postgresdb`).
- **`N8N_ENCRYPTION_KEY`** set explicitly and backed up — it encrypts every stored credential. Lose it and all credentials are unreadable.
- **`WEBHOOK_URL`** set to your public HTTPS URL behind a reverse proxy (Caddy, Traefik, Nginx) so webhook URLs are correct.
- **Queue mode** (`EXECUTIONS_MODE=queue`) with **Redis**: the main instance receives triggers and webhooks and enqueues executions; **worker** containers pull and run them. Scale workers horizontally for throughput; add dedicated webhook processors for very high webhook volume.
- Prune execution data (`EXECUTIONS_DATA_PRUNE=true`, `EXECUTIONS_DATA_MAX_AGE`) or the database balloons.

### Webhook node patterns
- n8n gives every Webhook node a **test URL** (`/webhook-test/...`, live only while you click "Listen") and a **production URL** (`/webhook/...`, live only when the workflow is **active**). Mixing them up is the #1 beginner bug.
- Use **Respond to Webhook** to return a custom status/body early, then continue processing.
- Authenticate webhooks (header auth, basic auth, or verify an HMAC in a Code node).

### The AI Agent node
The **AI Agent** node is a tools-calling agent assembled from sub-nodes:
- **Chat Model** — OpenAI, Anthropic, Gemini, Ollama, etc.
- **Memory** — Simple (window) memory for prototypes; **Postgres or Redis chat memory** keyed by a session id in production.
- **Tools** — HTTP Request tool, Code tool, other workflows (**Call n8n Workflow Tool**), vector-store retrieval, or **MCP Client** tools. Each tool's *name and description* is what the model reads to decide when to call it — write them like API docs.
- **Output parser** — Structured Output Parser for schema-shaped results.

Set a **max iterations** limit and give tools narrow, validated inputs. For deterministic steps, prefer plain nodes over asking the agent.

### Code node
Runs JavaScript (or Python) over items. Two modes: *Run Once for All Items* (`$input.all()`) or *Run Once for Each Item* (`$input.item`). Every item is `{ json: {...}, binary?: {...} }` and you must **return an array of items**. Built-ins include `$json`, `$node["Name"].json`, `$now` / `$today` (Luxon) and `$execution.id`.

### Expressions & credentials
Expressions like `{{ $json.email.toLowerCase() }}` map data between nodes. Store secrets in **Credentials**, never in expressions or Code nodes, so they're encrypted and not exported with workflow JSON.
''',
  flow: FlowDiagram(
    title: 'n8n queue-mode deployment',
    diagram: r'''
 Internet ─► Caddy/Traefik (HTTPS)
                 │
                 ▼
         ┌──────────────┐
         │ n8n main     │ UI, triggers,
         │ (webhooks)   │ schedules
         └──────┬───────┘
     enqueue    │
                ▼
         ┌──────────────┐
         │ Redis (Bull) │
         └──┬────────┬──┘
            ▼        ▼
       [worker 1] [worker N]  run jobs
            │        │
            └───┬────┘
                ▼
         Postgres: workflows,
         credentials (encrypted),
         executions''',
  ),
  code: [
    CodeSample(
      title: 'docker-compose.yml — n8n with Postgres, Redis and a worker',
      language: 'yaml',
      filename: 'docker-compose.yml',
      code: r'''
x-n8n-env: &n8n-env
  DB_TYPE: postgresdb
  DB_POSTGRESDB_HOST: postgres
  DB_POSTGRESDB_DATABASE: n8n
  DB_POSTGRESDB_USER: n8n
  DB_POSTGRESDB_PASSWORD: ${POSTGRES_PASSWORD}
  N8N_ENCRYPTION_KEY: ${N8N_ENCRYPTION_KEY}   # back this up!
  EXECUTIONS_MODE: queue
  QUEUE_BULL_REDIS_HOST: redis
  WEBHOOK_URL: https://n8n.example.com/
  GENERIC_TIMEZONE: Asia/Dubai
  EXECUTIONS_DATA_PRUNE: "true"
  EXECUTIONS_DATA_MAX_AGE: "336"              # hours (14 days)

services:
  postgres:
    image: postgres:16
    environment:
      POSTGRES_USER: n8n
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD}
      POSTGRES_DB: n8n
    volumes: [pg_data:/var/lib/postgresql/data]
    restart: unless-stopped

  redis:
    image: redis:7-alpine
    restart: unless-stopped

  n8n:
    image: docker.n8n.io/n8nio/n8n
    environment: *n8n-env
    ports: ["127.0.0.1:5678:5678"]   # expose only via the reverse proxy
    volumes: [n8n_data:/home/node/.n8n]
    depends_on: [postgres, redis]
    restart: unless-stopped

  n8n-worker:
    image: docker.n8n.io/n8nio/n8n
    command: worker
    environment: *n8n-env
    depends_on: [n8n]
    restart: unless-stopped
    deploy:
      replicas: 2

volumes:
  pg_data:
  n8n_data:
''',
      note: 'Generate secrets with `openssl rand -hex 32` and keep them in a .env file that is not committed.',
    ),
    CodeSample(
      title: 'Code node — normalise and dedupe leads (Run Once for All Items)',
      language: 'javascript',
      code: r'''
const seen = new Set();
const out = [];

for (const item of $input.all()) {
  const email = (item.json.email || '').trim().toLowerCase();
  if (!email.includes('@') || seen.has(email)) continue;  // drop invalid + duplicates
  seen.add(email);

  const domain = email.split('@')[1];
  const freeMail = ['gmail.com', 'outlook.com', 'yahoo.com'].includes(domain);

  out.push({
    json: {
      email,
      domain,
      isBusinessEmail: !freeMail,
      fullName: (item.json.name || '').trim(),
      receivedAt: $now.toISO(),        // Luxon DateTime
      runId: $execution.id,            // traceability
    },
  });
}

return out;  // must be an array of { json } items
''',
    ),
  ],
  pitfalls: [
    'Calling the test webhook URL from production systems — it only works while the editor is listening.',
    'Not setting or not backing up N8N_ENCRYPTION_KEY; migrating without it makes every credential unusable.',
    'Running production on SQLite in main mode, then hitting locks and memory limits under load.',
    'Vague AI Agent tool descriptions, so the agent calls the wrong tool or none at all.',
    'Using Simple Memory in production: it lives in process memory and is lost on restart and not shared across workers.',
  ],
  takeaways: [
    'Self-hosted n8n = no per-task fees and full data control; run it with Postgres and queue mode.',
    'Test URLs need the editor listening; production URLs need the workflow active.',
    'The AI Agent node is chat model + memory + tools; tool descriptions drive tool choice.',
    'Code nodes must return an array of { json } items.',
    'Secrets belong in encrypted Credentials, never in expressions or code.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'A client\'s Typeform posts to your n8n webhook, but nothing runs unless you have the editor open. Why?',
      options: [
        'Typeform requires polling',
        'They are using the /webhook-test/ URL instead of the production /webhook/ URL of an active workflow',
        'Queue mode is disabled',
        'The encryption key is missing',
      ],
      answer: 1,
      explanation: 'Test URLs only listen while you click "Listen for test event". Production URLs work when the workflow is active.',
    ),
    QuizQuestion(
      prompt: 'In n8n queue mode, what does Redis do?',
      options: [
        'Stores encrypted credentials',
        'Holds the execution queue that workers pull jobs from',
        'Serves the editor UI',
        'Caches LLM responses',
      ],
      answer: 1,
      explanation: 'The main instance enqueues executions in Redis (Bull); workers consume them. Postgres stores workflows and credentials.',
    ),
    QuizQuestion(
      prompt: 'Which memory sub-node suits a production chat agent running on multiple n8n workers?',
      options: [
        'Simple Memory (window buffer)',
        'No memory; resend the whole history manually',
        'Postgres or Redis chat memory keyed by session id',
        'A Code node that writes to a global variable',
      ],
      answer: 2,
      explanation: 'External memory is durable and shared across workers. Simple Memory lives in one process and resets on restart.',
    ),
  ],
);

// ---------------------------------------------------------------------------
const _l3 = Lesson(
  id: 'm2-l3',
  title: 'Make.com & Zapier: No-Code vs Code at Scale',
  summary: 'How Zapier tasks and Make operations are billed, how to cut them, and when to move to code.',
  minutes: 15,
  xp: 50,
  concept: r'''
## Two hosted giants, two billing models

**Zapier** — the largest app catalogue (thousands of integrations), the easiest UX, and the best choice when a non-technical owner will maintain the automation.
- Building blocks: **Zaps** (trigger + actions), **Filters**, **Paths** (branching), **Formatter**, **Code by Zapier** (JS/Python), **Webhooks by Zapier**, Tables and Interfaces.
- **Billing: tasks.** A task is counted for each *successful action step*. Triggers and filters that stop a run don't consume tasks. A 6-action Zap that runs 5,000 times uses ~30,000 tasks per month.

**Make (formerly Integromat)** — a visual canvas with stronger data manipulation: **routers**, **iterators** and **aggregators**, built-in JSON/array functions, and granular **error handler routes** (Resume, Ignore, Break, Rollback, Commit).
- **Billing: operations/credits.** Most module executions consume one, *including* scheduled polling triggers that run and the per-item executions after an iterator. A scenario that polls every minute burns ~43,000 operations a month before doing anything useful.

### Cost optimisation playbook
1. **Webhooks over polling** (instant triggers rather than scheduled checks).
2. **Filter first** — stop irrelevant runs before paid steps.
3. **Batch** — aggregate items and make one bulk API call instead of N single calls.
4. **Collapse steps** — one Code step that transforms five fields beats five Formatter steps.
5. **Lower schedule frequency** when real-time isn't needed.
6. **Move heavy loops to code or self-hosted n8n** — a loop over 1,000 rows is 1,000+ billable units on hosted platforms.

### No-code vs code decision
Choose **no-code** when: the flow is mostly linear, volume is modest, the business owner must edit it, and speed to value matters most.

Choose **code** (or self-hosted n8n with code nodes) when you need: complex branching or long-running state, high volume (where per-task pricing explodes), unit tests and version control, low latency, custom auth or protocols, or strict data-residency.

A healthy pattern for agencies: **prototype in no-code**, validate ROI with the client, then **graduate hot paths** to code or n8n once volume and requirements are proven. Always document the migration trigger ("over 50k tasks/month or more than 3 Paths → re-platform").
''',
  flow: FlowDiagram(
    title: 'Where the billable units go',
    diagram: r'''
 ZAPIER (tasks)            MAKE (operations)
 ──────────────            ─────────────────
 Trigger      free         Trigger poll   1
 Filter       free         Router         1*
 Action 1     1 task       Iterator       1
 Action 2     1 task         └ per item:
 Path → Act   1 task           module × N
                           Aggregator     1
 5k runs × 3 = 15k         5k × (3+N) ops

 * counting rules differ by plan/version —
   always check the platform's calculator''',
    caption: 'Per-item loops are where hosted no-code costs explode.',
  ),
  code: [
    CodeSample(
      title: 'Monthly platform cost model (plug in current plan prices)',
      language: 'python',
      filename: 'platform_cost.py',
      code: r'''
from dataclasses import dataclass

@dataclass
class Scenario:
    runs_per_month: int
    billable_steps_per_run: float   # actions (Zapier) or modules (Make)
    items_per_run: int = 1          # loop fan-out
    llm_cost_per_run: float = 0.0   # tokens, priced separately

def zapier_tasks(s: Scenario) -> int:
    return int(s.runs_per_month * s.billable_steps_per_run * s.items_per_run)

def make_ops(s: Scenario, polls_per_month: int = 0) -> int:
    # one op per module execution + idle polls of a scheduled trigger
    return int(s.runs_per_month * s.billable_steps_per_run * s.items_per_run
               + polls_per_month)

def n8n_self_hosted(vps_monthly: float = 24.0) -> float:
    return vps_monthly   # flat: no per-execution fee

lead_flow = Scenario(runs_per_month=8_000, billable_steps_per_run=5,
                     items_per_run=1, llm_cost_per_run=0.002)

print("Zapier tasks/mo:", zapier_tasks(lead_flow))           # 40,000
print("Make ops/mo:", make_ops(lead_flow, polls_per_month=43_200))
print("n8n VPS/mo: $", n8n_self_hosted())
print("LLM tokens/mo: $", lead_flow.runs_per_month * lead_flow.llm_cost_per_run)
# Map task/op counts onto the vendor's current pricing tiers to compare.
''',
    ),
  ],
  pitfalls: [
    'Scheduled Make scenarios polling every minute, consuming tens of thousands of operations doing nothing.',
    'Iterating over hundreds of items in a hosted platform when one bulk API call would do.',
    'Building logic so complex in Paths/routers that nobody can maintain it — a sign it should be code.',
    'Quoting clients a fixed price without modelling task/operation growth.',
    'Forgetting LLM token costs are billed separately from platform tasks.',
  ],
  takeaways: [
    'Zapier bills successful action steps (tasks); Make bills module executions (operations/credits).',
    'Webhooks, early filters, batching and fewer steps are the main cost levers.',
    'No-code wins on speed and owner-maintainability; code wins on volume, testing and control.',
    'Prototype in no-code, graduate proven hot paths to code or self-hosted n8n.',
    'Model platform cost and token cost separately when pricing a retainer.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'A Zap has a trigger, a filter, and 4 actions. It triggers 2,000 times; the filter stops 1,500 runs. How many tasks?',
      options: ['12,000', '8,000', '2,000', '2,500'],
      answer: 2,
      explanation: 'Only the 500 runs passing the filter execute 4 actions each: 500 × 4 = 2,000 tasks. Trigger and filter are free.',
    ),
    QuizQuestion(
      prompt: 'Which change usually cuts a Make scenario\'s operations the most?',
      options: [
        'Renaming modules',
        'Replacing a every-minute scheduled trigger with an instant webhook trigger',
        'Adding more error handlers',
        'Using a router instead of a filter',
      ],
      answer: 1,
      explanation: 'Idle scheduled polls consume operations every run. Instant triggers only run when there is data.',
    ),
    QuizQuestion(
      prompt: 'Which signal most strongly suggests moving an automation from Zapier to code?',
      options: [
        'The client wants a Slack notification',
        '60k tasks/month, nested Paths, and a need for unit tests',
        'It uses Google Sheets',
        'It was built last month',
      ],
      answer: 1,
      explanation: 'High volume, complex branching and testability requirements are the classic re-platforming triggers.',
    ),
  ],
);

// ---------------------------------------------------------------------------
const _l4 = Lesson(
  id: 'm2-l4',
  title: 'Connecting Business Stacks',
  summary: 'Slack, Gmail, Notion, HubSpot, Airtable, Google Sheets and Stripe: auth, limits and integration patterns.',
  minutes: 20,
  xp: 60,
  concept: r'''
## The tools every client already runs

AI automation value comes from wiring models into the systems where work happens. Know each API's auth model, rate limits and gotchas:

| System | Auth | Notes |
|---|---|---|
| **Slack** | Bot token (`xoxb-`) via an app with scopes; signing secret for inbound | `chat.postMessage` + **Block Kit** for rich messages and **interactive buttons** (great HITL approvals). Verify `X-Slack-Signature`; ack interactions within 3 s. Tiered rate limits per method. |
| **Gmail** | OAuth2 (user consent) or domain-wide delegation for Workspace | Push via `users.watch` → Google Pub/Sub, then fetch changes with `history.list`. Messages are base64url MIME — parse carefully. |
| **Notion** | Internal integration token or OAuth | The integration only sees pages/databases **explicitly shared** with it. Send `Notion-Version` header; ~3 requests/second average. Rich text is an array of blocks, not a string. |
| **HubSpot** | Private app token (Bearer) or OAuth | CRM v3 objects (contacts, companies, deals) + **search API** + associations. Dedupe on email/domain before creating. Burst and daily limits by tier. |
| **Airtable** | Personal access token / OAuth with scopes | 5 requests/second per base; batch up to 10 records per request. Field names are the API — renaming a column breaks integrations. |
| **Google Sheets** | Service account (share the sheet with its email) or OAuth | Great for prototypes and client-visible logs, **not** a database: per-minute quotas, no transactions, concurrency issues. |
| **Stripe** | Secret key (restricted keys preferred) | Event-driven via **signed webhooks**; use **idempotency keys** on writes; test mode keys for development. |

### Integration design checklist
1. **System of record** — which tool owns each field? Never let two systems both "win" silently.
2. **ID mapping** — store external IDs (HubSpot contact id ↔ Stripe customer id) so updates hit the right record.
3. **Upsert, don't insert** — search by a natural key (email, domain, order id) before creating.
4. **Sync direction & frequency** — one-way push, two-way sync (hard: needs conflict rules), or event-driven.
5. **Rate limits** — batch, queue and back off; Airtable and Notion limits are tight.
6. **Least privilege** — request only the scopes needed; use restricted Stripe keys.
7. **PII** — minimise what you send to LLMs; redact before prompting when possible (Module 7).

### The HITL approval pattern
LLM drafts → Slack message with **Approve / Edit / Reject** buttons → Slack posts the interaction to your endpoint → you verify the signature, ack immediately, then execute the approved action. This one pattern makes clients comfortable automating outreach, refunds and replies.
''',
  flow: FlowDiagram(
    title: 'Lead → CRM → Slack approval loop',
    diagram: r'''
 Gmail push (Pub/Sub)
        │ new inbound email
        ▼
 LLM extract {company, intent, score}
        │
        ▼
 HubSpot search by email ─► upsert
        │ contact_id stored
        ▼
 Slack Block Kit: [Approve][Reject]
        │ interaction (signed)
        ▼
 verify sig → ack < 3 s → queue
        │ approved
        ▼
 send reply (Gmail) + log (Sheets)''',
  ),
  code: [
    CodeSample(
      title: 'HubSpot upsert by email + Slack approval message',
      language: 'python',
      filename: 'crm_slack.py',
      code: r'''
import os
import httpx
from slack_sdk import WebClient

HS = httpx.Client(base_url="https://api.hubapi.com",
                  headers={"Authorization": f"Bearer {os.environ['HUBSPOT_TOKEN']}"},
                  timeout=20)
slack = WebClient(token=os.environ["SLACK_BOT_TOKEN"])

def upsert_contact(email: str, props: dict) -> str:
    found = HS.post("/crm/v3/objects/contacts/search", json={
        "filterGroups": [{"filters": [
            {"propertyName": "email", "operator": "EQ", "value": email}]}],
        "limit": 1,
    }).raise_for_status().json()
    if found["results"]:
        cid = found["results"][0]["id"]
        HS.patch(f"/crm/v3/objects/contacts/{cid}",
                 json={"properties": props}).raise_for_status()
        return cid
    created = HS.post("/crm/v3/objects/contacts",
                      json={"properties": {"email": email, **props}})
    return created.raise_for_status().json()["id"]

def request_approval(contact_id: str, draft: str, score: int) -> None:
    slack.chat_postMessage(
        channel="#sales-approvals",
        text=f"Approve outreach for contact {contact_id}?",   # fallback text
        blocks=[
            {"type": "section", "text": {"type": "mrkdwn",
             "text": f"*Lead score:* {score}/5\n>{draft[:2500]}"}},
            {"type": "actions", "elements": [
                {"type": "button", "style": "primary", "action_id": "approve",
                 "text": {"type": "plain_text", "text": "Approve"},
                 "value": contact_id},
                {"type": "button", "style": "danger", "action_id": "reject",
                 "text": {"type": "plain_text", "text": "Reject"},
                 "value": contact_id},
            ]},
        ],
    )
''',
    ),
  ],
  pitfalls: [
    'Creating duplicate CRM contacts because the flow inserts instead of searching by email first.',
    'Using Google Sheets as a production database and hitting quota and concurrency errors.',
    'Forgetting to share Notion pages with the integration, then debugging "object not found".',
    'Requesting broad OAuth scopes "just in case" — clients and app reviewers will push back.',
    'Executing the approved action inside the Slack interaction handler and missing the 3-second ack window.',
  ],
  takeaways: [
    'Know each API\'s auth model, rate limits and data shape before quoting a project.',
    'Decide a system of record per field and store cross-system IDs.',
    'Upsert by natural keys; batch and back off on tight rate limits.',
    'Slack interactive buttons are the simplest production HITL gate.',
    'Least-privilege scopes and PII minimisation are part of the integration, not an afterthought.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'Your Notion integration returns "object_not_found" for a database you can see in the browser. Most likely cause?',
      options: [
        'Notion is rate limiting you',
        'The database has not been shared with the integration',
        'You need the Gmail API',
        'The Notion-Version header is too new',
      ],
      answer: 1,
      explanation: 'Notion integrations only access pages and databases explicitly shared (connected) with them.',
    ),
    QuizQuestion(
      prompt: 'What is the correct way to handle a Slack button click that triggers a slow LLM + CRM action?',
      options: [
        'Do all the work, then respond to Slack',
        'Verify the signature, acknowledge within 3 seconds, then process asynchronously',
        'Ignore the signature to save time',
        'Ask the user to click again after processing',
      ],
      answer: 1,
      explanation: 'Slack requires a quick ack; slow work must move to a background job after verification.',
    ),
    QuizQuestion(
      prompt: 'Why is Google Sheets a poor production database for a high-volume automation?',
      options: [
        'It cannot store numbers',
        'Per-minute quotas, no transactions and concurrent-write conflicts',
        'It requires Stripe',
        'It does not support service accounts',
      ],
      answer: 1,
      explanation: 'Sheets is excellent for prototypes and visible logs, but quotas and the lack of transactions make it fragile at scale.',
    ),
  ],
);
