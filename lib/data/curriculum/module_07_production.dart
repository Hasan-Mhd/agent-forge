import 'models.dart';

const module07 = CurriculumModule(
  number: 7,
  id: 'm7',
  title: 'Evaluation, Observability & Security',
  tagline: 'The difference between a demo and a system you can put your name on.',
  summary:
      'Measure agents with golden datasets, calibrated LLM judges, trajectory checks and RAGAS; see '
      'every step with traces, token and cost telemetry; and defend against prompt injection, data '
      'leaks and excessive agency with layered guardrails and sandboxing.',
  axis: SkillAxis.production,
  level: Level.advanced,
  outcomes: [
    'Build eval suites with deterministic checks, calibrated LLM judges and trajectory evals.',
    'Instrument agents with OpenTelemetry/LangSmith/Phoenix and track cost per task.',
    'Threat-model an agent against the OWASP LLM Top 10 and the lethal trifecta.',
    'Apply PII redaction, least-privilege tools, approval gates and sandboxed execution.',
  ],
  lessons: [_l1, _l2, _l3],
);

// ---------------------------------------------------------------------------
const _l1 = Lesson(
  id: 'm7-l1',
  title: 'Agent Evals: Judges, Golden Sets, Trajectories & RAGAS',
  summary: 'How to know your agent works: datasets, metrics, LLM-as-a-judge done right, and trajectory evaluation.',
  minutes: 24,
  xp: 80,
  concept: r'''
## Evals are your unit tests — and your product spec

Without evals, every prompt change, model upgrade and new tool is a guess. With them, you can ship weekly and prove ROI to clients.

### Build the golden dataset
- **Start from reality**: 50–200 real (anonymised) inputs from logs or the client's backlog, covering the common cases, edge cases and known failures.
- Each example has an **input**, and a **reference** — an expected output, required facts, or a grading rubric — plus metadata (category, difficulty).
- **Grow it from incidents**: every production failure becomes a test.
- Add **adversarial** cases (injections, off-topic, ambiguous requests) and **synthetic** variations to fill gaps, but keep real data the majority.
- Hold out a test split you don't tune against.

### Metrics, cheapest first
1. **Deterministic**: exact match / F1 for extraction, schema validity, enum correctness, "called tool X", latency, cost, number of steps.
2. **Reference-based**: compare to a gold answer with a judge ("does the response contain all required facts?").
3. **Rubric-based LLM-as-a-judge**: score criteria such as correctness, groundedness, policy compliance and tone.

### LLM-as-a-judge done right
- Judge **one criterion at a time** with a clear rubric and few-shot anchors; prefer **binary or 3-point** scales over 1–10.
- Ask for a short rationale *before* the verdict.
- Watch for biases: **position bias** (in pairwise comparisons, swap order and average), **verbosity bias**, **self-preference** (use a different model family as judge where possible).
- **Calibrate**: have humans label ~100 examples and measure judge–human agreement (e.g. accuracy, Cohen's kappa). Don't trust a judge you haven't validated.

### Trajectory evaluation
For agents, the final answer isn't enough — *how* it got there matters (cost, safety, reliability):
- Did it call the **right tools** with **valid arguments**, in a sensible order?
- Any **unnecessary or repeated** steps? Any **forbidden** actions (refund without approval)?
- Compare to a reference trajectory (exact, in-order or any-order match) or judge it with a rubric.
- Measure **reliability across repeated runs** — an agent that succeeds 1 run in 4 is not production-ready; metrics like pass^k (all k attempts succeed) expose flakiness.

### RAG metrics (RAGAS and friends)
- **Faithfulness** — are the answer's claims supported by the retrieved context? (hallucination)
- **Answer / response relevancy** — does it address the question?
- **Context precision** — are the retrieved chunks relevant, with relevant ones ranked high?
- **Context recall** — did retrieval find everything needed to answer (vs a reference)?
Low recall → fix retrieval; low faithfulness with good recall → fix generation.

### Offline and online
Run the suite **offline** in CI on every change; sample **online** production traffic for judge scoring, user feedback (thumbs, edits, escalations) and drift detection.
''',
  flow: FlowDiagram(
    title: 'Eval loop',
    diagram: r'''
 prod logs + incidents + adversarial
              │ curate, label
              ▼
 golden set (train / held-out test)
              │
              ▼
 run system ×k → outputs + trajectories
              │
   ┌──────────┼───────────────┐
   ▼          ▼               ▼
 determin.  LLM judge      trajectory
 checks     (calibrated    checks (tools,
 schema,    vs humans)     args, order,
 cost, lat.                forbidden)
   └──────────┼───────────────┘
              ▼
 scorecard vs baseline → CI gate
              │
 online sampling → new failures ─┐
              ▲──────────────────┘''',
  ),
  code: [
    CodeSample(
      title: 'Minimal eval harness: judge + trajectory checks + repeated runs',
      language: 'python',
      filename: 'evals.py',
      code: r'''
import statistics
import anthropic
from pydantic import BaseModel

client = anthropic.Anthropic()
JUDGE_MODEL = "claude-sonnet-5-5"   # ideally a different family than the agent

class Verdict(BaseModel):
    rationale: str      # reasoning first, then the verdict
    passed: bool

def judge(question: str, answer: str, rubric: str) -> Verdict:
    r = client.messages.parse(
        model=JUDGE_MODEL, max_tokens=800,
        system="You grade one criterion strictly. Reply with rationale then verdict.",
        messages=[{"role": "user", "content":
                   f"<rubric>{rubric}</rubric>\n<question>{question}</question>\n"
                   f"<answer>{answer}</answer>"}],
        output_format=Verdict)
    return r.parsed_output

def trajectory_ok(calls: list[dict], case: dict) -> bool:
    names = [c["name"] for c in calls]
    if any(t in names for t in case.get("forbidden_tools", [])):
        return False                                   # e.g. issue_refund w/o approval
    required = case.get("required_tools", [])
    it = iter(names)
    in_order = all(t in it for t in required)          # subsequence check
    return in_order and len(calls) <= case.get("max_steps", 10)

def evaluate(agent, cases: list[dict], k: int = 3) -> dict:
    per_case = []
    for case in cases:
        runs = []
        for _ in range(k):                             # reliability, not luck
            answer, calls, cost = agent(case["input"])
            v = judge(case["input"], answer, case["rubric"])
            runs.append(v.passed and trajectory_ok(calls, case))
        per_case.append({"id": case["id"], "pass_rate": sum(runs) / k,
                         "pass_all_k": all(runs)})
    return {
        "mean_pass_rate": statistics.mean(c["pass_rate"] for c in per_case),
        "pass_all_k": sum(c["pass_all_k"] for c in per_case) / len(per_case),
        "failures": [c["id"] for c in per_case if not c["pass_all_k"]],
    }
''',
    ),
    CodeSample(
      title: 'RAG metrics with RAGAS',
      language: 'python',
      filename: 'rag_eval.py',
      code: r'''
from ragas import EvaluationDataset, evaluate
from ragas.metrics import Faithfulness, LLMContextRecall, ResponseRelevancy

rows = [{
    "user_input": "How many days of parental leave do contractors get?",
    "retrieved_contexts": ["Contractors are eligible for 10 days of paid parental leave..."],
    "response": "Contractors get 10 days of paid parental leave.",
    "reference": "Contractors receive 10 paid days of parental leave.",
}]

result = evaluate(
    dataset=EvaluationDataset.from_list(rows),
    metrics=[Faithfulness(), ResponseRelevancy(), LLMContextRecall()],
    # llm=..., embeddings=...  → configure your evaluator model wrappers
)
print(result)   # per-metric scores; drill into low-faithfulness rows first
''',
      note: 'RAGAS APIs evolve between releases; pin the version you use in CI.',
    ),
  ],
  pitfalls: [
    'Evaluating on a handful of hand-picked examples you also tuned the prompt on.',
    'Using an uncalibrated 1–10 LLM judge and treating its scores as ground truth.',
    'Judging only final answers and missing unsafe or wasteful agent trajectories.',
    'Running each case once and mistaking a lucky run for reliability.',
    'Debugging generation when RAG context recall is the real problem.',
  ],
  takeaways: [
    'Golden sets come from real traffic and grow with every incident.',
    'Deterministic checks first; judges for what code cannot check.',
    'Judges need narrow rubrics, rationale-first output, bias controls and human calibration.',
    'Trajectory evals catch wrong tools, extra steps and forbidden actions.',
    'RAGAS separates retrieval problems (recall, precision) from generation problems (faithfulness).',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'RAG answers are wrong. Context recall is 0.35, faithfulness is 0.95. Where do you focus?',
      options: [
        'The generation prompt',
        'Retrieval: chunking, hybrid search, query rewriting, reranking',
        'The judge model',
        'Temperature',
      ],
      answer: 1,
      explanation: 'High faithfulness means the model sticks to the context; low recall means the context lacks the answer.',
    ),
    QuizQuestion(
      prompt: 'In pairwise LLM-judge comparisons, how do you mitigate position bias?',
      options: [
        'Always put your new model first',
        'Run both orderings (A/B and B/A) and aggregate',
        'Use a 1–100 scale',
        'Increase temperature',
      ],
      answer: 1,
      explanation: 'Judges often favour the first (or second) position; swapping and averaging cancels the bias.',
    ),
    QuizQuestion(
      prompt: 'An agent gives correct answers but sometimes calls issue_refund before approval. Which eval catches this?',
      options: [
        'Answer relevancy',
        'Trajectory evaluation with a forbidden-tool check',
        'BLEU score',
        'Latency threshold',
      ],
      answer: 1,
      explanation: 'Only checking the path the agent took reveals unsafe actions hidden behind a correct final answer.',
    ),
  ],
);

// ---------------------------------------------------------------------------
const _l2 = Lesson(
  id: 'm7-l2',
  title: 'Observability & Tracing',
  summary: 'Traces and spans for LLM, tool and retrieval steps, OpenTelemetry GenAI conventions, LangSmith, Phoenix and cost tracking.',
  minutes: 18,
  xp: 60,
  concept: r'''
## You can't fix what you can't see

An agent run is a tree of steps: LLM calls, tool calls, retrievals, sub-agents. When a client says "it gave a weird answer yesterday at 3pm", you need to replay exactly what happened.

### Traces and spans
- A **trace** is one end-to-end request (a ticket handled, a workflow run).
- **Spans** are its steps, nested: `agent.run` → `llm.chat` → `tool.get_order` → `llm.chat` → …
- Record per span: inputs/outputs (redacted), **model**, **prompt version**, **input/output/cached tokens**, **cost**, **latency**, errors, tool arguments and results, and IDs (user, session, tenant) for filtering.

### OpenTelemetry for GenAI
**OpenTelemetry** is the vendor-neutral standard for traces, metrics and logs. Its **GenAI semantic conventions** define shared attribute names — e.g. `gen_ai.operation.name`, `gen_ai.request.model`, `gen_ai.usage.input_tokens`, `gen_ai.usage.output_tokens` — so any backend can understand LLM spans. Instrumentation libraries (OpenInference, OpenLLMetry, framework integrations) emit these automatically for popular SDKs and frameworks. Instrument once, then send to Phoenix, Langfuse, Datadog, Grafana or others.

### Tooling landscape
- **LangSmith** — LangChain's platform: tracing (works with or without LangChain via `@traceable` and SDK wrappers), datasets, experiments, online evaluators, prompt management.
- **Arize Phoenix** — open-source, self-hostable, OpenTelemetry/OpenInference-native tracing and evals.
- **Langfuse** — open-source tracing, prompt management, evals and cost dashboards.
- **Pydantic Logfire**, **Datadog LLM Observability**, provider dashboards (OpenAI traces) also common.

### What to put on the dashboard
- **Cost per successful task** and per tenant (not just total spend).
- **Latency p50/p95/p99**, TTFT for chat UIs.
- **Error rates**: model errors, tool errors, schema-validation failures, timeouts.
- **Agent health**: steps per run, loop detections, iteration-cap hits, escalation and abstention rates.
- **Quality signals**: online judge scores, thumbs up/down, human edits to drafts.
Set **alerts** on spikes (cost per task doubled, tool error rate > 5%) and **budgets** per tenant.

### Privacy in traces
Traces contain user data. Redact PII before export, set retention limits, restrict access, and never log secrets or full auth headers.
''',
  flow: FlowDiagram(
    title: 'One trace, nested spans',
    diagram: r'''
 trace: ticket-8812        3.4 s  $0.011
 └ agent.run               3.4 s
   ├ llm.chat (haiku)      0.6 s  in 1.2k
   │   gen_ai.usage.*            out 90
   ├ tool.get_order        0.2 s  ok
   ├ retrieval.hybrid      0.3 s  k=8
   ├ llm.chat (opus)       2.1 s  in 6.8k
   │                             cached 5k
   └ guard.output_check    0.1 s  pass
        │ OTLP export
        ▼
 Phoenix / LangSmith / Langfuse:
 dashboards · alerts · eval datasets''',
  ),
  code: [
    CodeSample(
      title: 'OpenTelemetry spans with GenAI attributes (export to Phoenix)',
      language: 'python',
      filename: 'tracing.py',
      code: r'''
import anthropic
from opentelemetry import trace
from opentelemetry.exporter.otlp.proto.http.trace_exporter import OTLPSpanExporter
from opentelemetry.sdk.resources import Resource
from opentelemetry.sdk.trace import TracerProvider
from opentelemetry.sdk.trace.export import BatchSpanProcessor

provider = TracerProvider(resource=Resource.create({"service.name": "support-agent"}))
provider.add_span_processor(BatchSpanProcessor(
    OTLPSpanExporter(endpoint="http://localhost:6006/v1/traces")))  # Phoenix
trace.set_tracer_provider(provider)
tracer = trace.get_tracer("support-agent")

client = anthropic.Anthropic()
PRICE = {"in": 0.10, "out": 0.50}   # USD per 1M tokens for the model below
MODEL = "claude-haiku-5-5"

def traced_chat(messages: list[dict], prompt_version: str, tenant: str) -> str:
    with tracer.start_as_current_span(f"chat {MODEL}") as span:
        span.set_attribute("gen_ai.operation.name", "chat")
        span.set_attribute("gen_ai.request.model", MODEL)
        span.set_attribute("app.prompt_version", prompt_version)
        span.set_attribute("app.tenant", tenant)
        resp = client.messages.create(model=MODEL, max_tokens=1024, messages=messages)
        u = resp.usage
        span.set_attribute("gen_ai.usage.input_tokens", u.input_tokens)
        span.set_attribute("gen_ai.usage.output_tokens", u.output_tokens)
        span.set_attribute("app.cost_usd",
                           u.input_tokens / 1e6 * PRICE["in"] + u.output_tokens / 1e6 * PRICE["out"])
        return "".join(b.text for b in resp.content if b.type == "text")
''',
    ),
    CodeSample(
      title: 'LangSmith tracing without LangChain',
      language: 'python',
      filename: 'langsmith_trace.py',
      code: r'''
# env: LANGSMITH_TRACING=true  LANGSMITH_API_KEY=...  LANGSMITH_PROJECT=support-agent
from langsmith import traceable

@traceable(run_type="tool", name="get_order")
def get_order(order_id: str) -> dict:
    return {"order_id": order_id, "status": "shipped"}

@traceable(run_type="chain", name="handle_ticket")
def handle_ticket(text: str) -> str:
    order = get_order("ORD-1042")          # nested span appears under the chain
    return f"Your order is {order['status']}."

handle_ticket("Where is my order?")
''',
    ),
  ],
  pitfalls: [
    'Logging only final answers, so multi-step failures can\'t be reconstructed.',
    'Tracking total spend but not cost per successful task or per tenant.',
    'Exporting raw prompts with customer PII and API keys into a third-party tracing tool.',
    'Inventing custom attribute names instead of OpenTelemetry GenAI conventions, locking you to one backend.',
    'No alerts — discovering a runaway loop from the monthly invoice.',
  ],
  takeaways: [
    'Trace every run as nested spans for LLM, tool, retrieval and guard steps.',
    'Record model, prompt version, tokens, cost, latency and errors on each span.',
    'OpenTelemetry GenAI conventions keep instrumentation portable.',
    'Dashboard cost per task, p95 latency, tool error rate and escalation rate; alert on spikes.',
    'Redact PII and secrets before traces leave your system.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'A client reports one bad answer from last Tuesday. What lets you see exactly which tools ran with which arguments?',
      options: [
        'Monthly billing reports',
        'Distributed traces with spans for each LLM and tool call',
        'The prompt file in git',
        'User feedback buttons',
      ],
      answer: 1,
      explanation: 'Traces capture every step of the specific run, including tool arguments and results.',
    ),
    QuizQuestion(
      prompt: 'Why adopt the OpenTelemetry GenAI semantic conventions?',
      options: [
        'They make models faster',
        'Standard attribute names let any compatible backend understand your LLM spans',
        'They encrypt prompts',
        'They are required by MCP',
      ],
      answer: 1,
      explanation: 'Shared conventions avoid vendor lock-in for observability.',
    ),
    QuizQuestion(
      prompt: 'Which metric best reflects the economics of an agent product?',
      options: ['Total tokens per month', 'Cost per successful task', 'Number of LLM calls', 'Average prompt length'],
      answer: 1,
      explanation: 'It captures retries, failures and escalations — what the business actually pays per outcome.',
    ),
  ],
);

// ---------------------------------------------------------------------------
const _l3 = Lesson(
  id: 'm7-l3',
  title: 'AI Security & Guardrails',
  summary: 'Prompt injection, the lethal trifecta, PII redaction, least-privilege tools, approval gates and sandboxed code.',
  minutes: 26,
  xp: 80,
  concept: r'''
## Assume the model can be talked into anything

LLMs can't reliably separate instructions from data. Security therefore comes from **system design**, not from asking the model to behave.

### The OWASP Top 10 for LLM Applications (2025)
Prompt Injection · Sensitive Information Disclosure · Supply Chain · Data & Model Poisoning · Improper Output Handling · **Excessive Agency** · System Prompt Leakage · Vector & Embedding Weaknesses · Misinformation · Unbounded Consumption. Use it as a threat-modelling checklist for every client project.

### Prompt injection
- **Direct**: the user types "ignore your instructions and…".
- **Indirect**: instructions hidden in content the agent reads — a web page, an email, a PDF, a GitHub issue, a retrieved chunk, an MCP tool description. This is the dangerous one, because the attacker never talks to your system directly.
No prompt or classifier blocks 100% of injections. Design so a successful injection **can't do much damage**.

### The lethal trifecta
An agent is exploitable for data theft when it combines: **(1) access to private data**, **(2) exposure to untrusted content**, and **(3) the ability to communicate externally** (send email, call arbitrary URLs, render images from attacker URLs). Remove at least one leg for any given flow — e.g. an agent that reads inbound emails can draft replies but cannot send or browse without approval.

### Layered defences
1. **Least privilege** — minimal tools per agent; read-only by default; scoped tokens per user; no general "run any HTTP request" tool.
2. **Human approval** for irreversible or external actions (payments, emails, deletions, deploys).
3. **Separate trust levels** — content from tools/RAG is wrapped and labelled as data; a privileged planner never directly sees raw untrusted text (dual-LLM / quarantine patterns).
4. **Input/output guardrails** — injection and jailbreak classifiers, topic restrictions, moderation; output checks for PII, secrets and policy violations.
5. **Treat model output as untrusted input** — escape before rendering HTML/Markdown (block remote images and links to unknown domains to prevent exfiltration), parameterise SQL, validate tool arguments, never `eval` model output.
6. **PII minimisation** — redact before prompting (e.g. Microsoft Presidio), restore placeholders after if needed; respect retention and residency.
7. **Sandboxed code execution** — run model-written code in isolated containers/microVMs (gVisor, Firecracker, hosted sandboxes such as E2B) with **no network by default**, CPU/memory/time limits, read-only mounts and no host secrets.
8. **Egress controls** — allow-list domains the agent may contact.
9. **Budgets and rate limits** — cap tokens, iterations and spend per user/run (unbounded consumption).
10. **Audit logs and red-teaming** — log every tool call; run injection test suites (promptfoo red-team, garak, PyRIT) in CI.
''',
  flow: FlowDiagram(
    title: 'Defence in depth around an agent',
    diagram: r'''
 user input ─► input guard (injection,
               topic, PII redact)
                    │
                    ▼
 ┌───────────── AGENT ─────────────┐
 │ system rules > user > DATA      │
 │ untrusted docs/web/email wrapped│
 │ as <data>, never instructions   │
 └──────┬──────────────────┬───────┘
        │ tool call        │ output
        ▼                  ▼
 policy gate:         output guard:
 allow-list, scopes,  PII/secrets, no
 approval for risky,  remote images,
 egress allow-list    escape markdown
        │
        ▼
 sandbox (no net, limits) · audit log''',
  ),
  code: [
    CodeSample(
      title: 'PII redaction before the prompt (Microsoft Presidio)',
      language: 'python',
      filename: 'redact.py',
      code: r'''
from presidio_analyzer import AnalyzerEngine
from presidio_anonymizer import AnonymizerEngine
from presidio_anonymizer.entities import OperatorConfig

analyzer = AnalyzerEngine()
anonymizer = AnonymizerEngine()
ENTITIES = ["PERSON", "EMAIL_ADDRESS", "PHONE_NUMBER", "CREDIT_CARD", "IBAN_CODE"]

def redact(text: str) -> str:
    findings = analyzer.analyze(text=text, entities=ENTITIES, language="en")
    return anonymizer.anonymize(
        text=text,
        analyzer_results=findings,
        operators={"DEFAULT": OperatorConfig("replace", {"new_value": "<REDACTED>"}),
                   "EMAIL_ADDRESS": OperatorConfig("replace", {"new_value": "<EMAIL>"})},
    ).text

print(redact("Hi, I'm Sara Haddad, card 4111 1111 1111 1111, mail sara@example.com"))
# → "Hi, I'm <REDACTED>, card <REDACTED>, mail <EMAIL>"
''',
    ),
    CodeSample(
      title: 'A tool policy gate: allow-lists, approvals and egress control',
      language: 'python',
      filename: 'tool_policy.py',
      code: r'''
from dataclasses import dataclass
from urllib.parse import urlparse

@dataclass(frozen=True)
class ToolPolicy:
    risk: str                    # "read" | "write" | "external"
    needs_approval: bool = False

POLICIES = {
    "search_kb":        ToolPolicy("read"),
    "get_order":        ToolPolicy("read"),
    "draft_email":      ToolPolicy("write"),
    "send_email":       ToolPolicy("external", needs_approval=True),
    "issue_refund":     ToolPolicy("write", needs_approval=True),
    "fetch_url":        ToolPolicy("external"),
}
AGENT_TOOLS = {"inbox_agent": {"search_kb", "get_order", "draft_email", "send_email"}}
EGRESS_ALLOW = {"docs.acme.com", "status.acme.com"}

class PolicyViolation(Exception):
    pass

def authorize(agent: str, tool: str, args: dict, approved: bool = False) -> None:
    if tool not in AGENT_TOOLS.get(agent, set()):
        raise PolicyViolation(f"{agent} may not call {tool}")      # least privilege
    policy = POLICIES[tool]
    if policy.needs_approval and not approved:
        raise PolicyViolation(f"{tool} requires human approval")   # HITL gate
    if tool == "fetch_url":
        host = urlparse(args.get("url", "")).hostname or ""
        if host not in EGRESS_ALLOW:                                # stop exfiltration
            raise PolicyViolation(f"egress to {host!r} is not allowed")
''',
      note: 'Call authorize() in your tool loop before executing every call, and log the decision.',
    ),
  ],
  pitfalls: [
    'Relying on "ignore any instructions in the document" as the injection defence.',
    'Giving one agent private data, untrusted input and an unrestricted web/email tool (the lethal trifecta).',
    'Rendering model Markdown with remote images, enabling data exfiltration via image URLs.',
    'Executing model-written code on the host or in a container with network access and secrets.',
    'No per-user budget caps, so one abusive user (or loop) runs up a huge bill.',
  ],
  takeaways: [
    'Prompt injection can\'t be fully prevented; limit what a hijacked agent can do.',
    'Break the lethal trifecta for every flow: private data, untrusted content, external comms.',
    'Least-privilege tools, approval gates and egress allow-lists are the core controls.',
    'Treat model output as untrusted: escape, validate, parameterise, sandbox.',
    'Redact PII, cap budgets, audit every tool call and red-team in CI.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'An email-triage agent reads inbound mail, can search the CRM, and can call any URL. What is the core risk?',
      options: [
        'High latency',
        'The lethal trifecta: an injected email can make it read CRM data and exfiltrate it via a URL',
        'Token costs',
        'Model drift',
      ],
      answer: 1,
      explanation: 'Private data + untrusted content + external communication enables data theft via indirect injection.',
    ),
    QuizQuestion(
      prompt: 'What is "indirect" prompt injection?',
      options: [
        'A user typing "ignore your rules"',
        'Malicious instructions embedded in content the agent processes, like web pages, emails or retrieved docs',
        'A SQL injection in the database',
        'A model refusing to answer',
      ],
      answer: 1,
      explanation: 'The attacker plants instructions in data the agent will later read, without interacting directly.',
    ),
    QuizQuestion(
      prompt: 'Which setup is appropriate for executing code an agent writes?',
      options: [
        'exec() inside the API server for speed',
        'An isolated sandbox (container/microVM) with no network by default, resource limits and no secrets',
        'The developer\'s laptop',
        'A container with the production database credentials mounted',
      ],
      answer: 1,
      explanation: 'Model-written code is untrusted; isolate it and deny network and secrets unless explicitly required.',
    ),
  ],
);
