import 'models.dart';

const module01 = CurriculumModule(
  number: 1,
  id: 'm1',
  title: 'Foundations of AI, LLMs & Automation',
  tagline: 'How models really work, how to pick them, and how to wire them to the world.',
  summary:
      'Build the mental model every later module relies on: tokens and sampling, the cost and '
      'latency equation, choosing and routing between model tiers, forcing reliable JSON, and the '
      'HTTP plumbing (auth, webhooks, rate limits, retries) that every automation sits on.',
  axis: SkillAxis.foundations,
  level: Level.beginner,
  outcomes: [
    'Estimate the token cost and latency of any LLM call before you ship it.',
    'Choose between frontier, fast and open-weights models and route by task.',
    'Get schema-valid JSON out of a model every time with Pydantic / Zod.',
    'Call APIs safely: OAuth2, webhook signatures, 429 handling and jittered backoff.',
  ],
  lessons: [_l1, _l2, _l3, _l4],
);

// ---------------------------------------------------------------------------
const _l1 = Lesson(
  id: 'm1-l1',
  title: 'How LLMs Work Under the Hood',
  summary: 'Tokens, context windows, sampling (temperature, top-p) and the latency-vs-cost equation.',
  minutes: 18,
  xp: 50,
  concept: r'''
## A next-token machine

A large language model is a transformer trained to predict **the next token** given all previous tokens. Generation is a loop: the model scores every token in its vocabulary, one token is *sampled*, appended to the input, and the loop repeats until a stop token or `max_tokens` is reached. Everything you will build — agents included — is this loop with extra plumbing.

### Tokens, not words
Text is split by a tokenizer (usually a byte-pair-encoding variant) into sub-word pieces. Rules of thumb for English: **1 token ≈ 4 characters ≈ 0.75 words**. Code, JSON, non-Latin scripts and numbers usually cost *more* tokens per character. Every price, limit and latency figure is measured in tokens, so always count, never guess.

### The context window
The context window is the maximum number of tokens the model can attend to in a single request — **input and output share it**. A 200K-token window with a 150K-token prompt leaves at most 50K for the answer. Modern frontier models offer 200K–1M tokens, but *capacity is not quality*: recall degrades for facts buried mid-context ("lost in the middle"), and every extra token adds cost and latency. Module 3 covers how to spend context deliberately.

### Sampling: temperature, top-p, top-k
The model outputs logits `z`; probabilities are `softmax(z / T)`.
- **Temperature `T`** — low (0–0.3) sharpens the distribution → focused, repeatable output for extraction and classification. High (0.8–1.2) flattens it → more varied, creative output.
- **Top-p (nucleus)** — sample only from the smallest set of tokens whose cumulative probability ≥ p (e.g. 0.9). Cuts the long tail of unlikely tokens.
- **Top-k** — sample only from the k most likely tokens.

Tune **one** of temperature or top-p, not both. Note that `temperature = 0` is *not* a determinism guarantee: batching and floating-point non-associativity on GPUs can still change outputs. And many 2026 reasoning models **fix or reject sampling parameters entirely** — you steer them with a reasoning-effort setting and clear instructions instead.

### Reasoning ("thinking") models
Reasoning models spend extra hidden or summarised tokens thinking before they answer. Those thinking tokens are **billed as output** and add latency, so reserve high effort for genuinely hard, multi-step problems.

### The latency equation
`latency ≈ TTFT + output_tokens ÷ tokens_per_second`
- **TTFT (time to first token)** is dominated by *prefill* — processing your input. Long prompts mean slow starts; prompt caching (reusing the KV-cache of an identical prefix) cuts it dramatically.
- **Decode** speed is per output token. Output length is usually the biggest latency lever you control: ask for concise answers and structured fields instead of essays.
- **Streaming** doesn't make the model faster, but it makes the UI *feel* faster.

### The cost equation
`cost = in_tokens × in_price + out_tokens × out_price` (prices per million tokens). Output tokens typically cost **4–5× input tokens**, and cached input reads cost a small fraction of fresh input. In agent loops the whole conversation is re-sent every turn, so input cost grows roughly quadratically with the number of turns — the hidden reason "simple" agents get expensive.
''',
  flow: FlowDiagram(
    title: 'One generation request',
    diagram: r'''
 prompt text
     │  tokenizer (BPE)
     ▼
 [tok][tok][tok] ... (input tokens)
     │  PREFILL  ── dominates TTFT
     ▼
 ┌──────────────────────────────┐
 │ transformer → logits → soft- │
 │ max(z/T) → top-p filter →    │◄─┐
 │ sample 1 token               │  │
 └──────────────┬───────────────┘  │
                │ DECODE loop      │
                ├──── append ──────┘
                ▼
   stop token / max_tokens
                │
                ▼
 usage: in_tok × $in + out_tok × $out''',
    caption: 'Prefill sets time-to-first-token; the decode loop sets total latency and output cost.',
  ),
  code: [
    CodeSample(
      title: 'Count tokens and estimate cost before you call',
      language: 'python',
      filename: 'estimate.py',
      code: r'''
import tiktoken
import anthropic

# Prices in USD per 1M tokens — keep these in config, they change often.
PRICES = {
    "claude-opus-5-5":  {"in": 4.00, "out": 20.00},
    "claude-haiku-5-5": {"in": 0.10, "out": 0.50},
}

def estimate_cost(model: str, in_tok: int, out_tok: int) -> float:
    p = PRICES[model]
    return in_tok / 1e6 * p["in"] + out_tok / 1e6 * p["out"]

prompt = open("support_ticket.txt").read()

# OpenAI-family models: count locally with tiktoken.
enc = tiktoken.get_encoding("o200k_base")
print("approx tokens (o200k):", len(enc.encode(prompt)))

# Claude: tokenizers differ per vendor, so ask the API (free endpoint).
client = anthropic.Anthropic()
count = client.messages.count_tokens(
    model="claude-haiku-5-5",
    messages=[{"role": "user", "content": prompt}],
)
in_tok = count.input_tokens
print(f"exact input tokens: {in_tok}")

# Budget ~300 output tokens for a concise structured answer.
for model in PRICES:
    print(model, f"${estimate_cost(model, in_tok, 300):.5f} per call")
''',
      note: 'Multiply by daily volume: 0.4¢ per call × 50k calls/day is \$200/day.',
    ),
  ],
  pitfalls: [
    'Estimating cost from word counts. JSON, code and non-English text can use 2–3× more tokens than you expect — count with the vendor tokenizer.',
    'Forgetting that input and output share the context window, then getting truncated answers when the prompt grows.',
    'Treating temperature 0 as deterministic and building tests that assert exact output strings.',
    'Tuning temperature and top-p together, which makes behaviour hard to reason about.',
    'Ignoring that agent loops resend the full history every turn, so the 10th step costs far more than the 1st.',
  ],
  takeaways: [
    'An LLM is a next-token sampler in a loop; agents are that loop plus tools and state.',
    'Measure everything in tokens: limits, latency and cost are all token-denominated.',
    'Latency ≈ TTFT (input/prefill) + output tokens ÷ speed; shorter outputs are the biggest win.',
    'Output tokens cost several times more than input tokens; caching makes repeated prefixes cheap.',
    'Reasoning models trade money and latency for quality — use high effort only where it pays.',
  ],
  quiz: [
    QuizQuestion(
      prompt:
          'Your prompt is 190K tokens and the model has a 200K context window. What is the most likely problem?',
      options: [
        'The model will ignore the system prompt',
        'At most ~10K tokens remain for the output, so long answers get truncated',
        'Temperature is automatically set to 0',
        'Nothing — context only limits input tokens',
      ],
      answer: 1,
      explanation:
          'Input and output share the context window. With 190K tokens of input, only about 10K remain for generation.',
    ),
    QuizQuestion(
      prompt: 'Users complain the assistant "takes forever to start answering" on long documents. Which lever helps TTFT most?',
      options: [
        'Raising temperature',
        'Asking for a shorter answer',
        'Prompt caching the long, stable document prefix',
        'Switching from top-p to top-k sampling',
      ],
      answer: 2,
      explanation:
          'TTFT is dominated by prefill of the input. Caching an identical prefix skips most of that work; shorter output reduces total time, not time to first token.',
    ),
    QuizQuestion(
      prompt: 'Why does a 12-step agent loop usually cost much more than 12 × a single call?',
      options: [
        'Tool calls are billed at a premium rate',
        'Each step resends the growing conversation, so input tokens accumulate roughly quadratically',
        'Agents always use the most expensive model',
        'Streaming doubles the token count',
      ],
      answer: 1,
      explanation:
          'Every turn re-sends all prior messages and tool results as input, so total input tokens grow much faster than linearly with the number of steps.',
    ),
  ],
);

// ---------------------------------------------------------------------------
const _l2 = Lesson(
  id: 'm1-l2',
  title: 'Model Landscape & Selection Strategy',
  summary: 'Frontier reasoning vs fast/cheap vs open-weights models, and routing each task to the right tier.',
  minutes: 16,
  xp: 50,
  concept: r'''
## Three tiers, not one "best model"

In 2026 no serious team runs everything on one model. Think in tiers:

| Tier | Examples (families) | Use it for |
|---|---|---|
| **Frontier reasoning** | Claude Opus / Fable, GPT-5-class, Gemini Pro | Planning, complex tool use, code, ambiguous judgment calls |
| **Fast & cheap** | Claude Haiku, GPT mini/nano, Gemini Flash / Flash-Lite | Classification, extraction, routing, summarising, high-volume steps |
| **Open weights** | Llama, Qwen, DeepSeek, Mistral, gpt-oss | Data that can't leave your VPC, offline/edge, fine-tuning, cost floors at scale |

Price gaps between tiers are often **20–40×**. A pipeline that sends every ticket to a frontier model when 80% are simple "where is my order?" questions is burning money.

### How to choose — with evidence
1. **Build a small eval set first** (30–100 real examples with expected outputs; Module 7). Leaderboards measure someone else's task.
2. Score candidates on: **task accuracy**, **tool-calling reliability**, **latency (p50/p95)**, **cost per successful task** (not per call — a cheap model that needs three retries isn't cheap), **context length**, and **data constraints** (residency, retention, licence).
3. Pick the *cheapest model that clears your quality bar* per task, then re-run the eval whenever a new model ships.

### Open weights in practice
Run them with **Ollama** or **llama.cpp** for local dev, and **vLLM** or **SGLang** for production throughput (continuous batching, paged KV-cache). Quantised 4-bit models fit consumer GPUs but lose some accuracy — measure it. Check licences: some "open" models restrict commercial use above a user threshold.

### Routing patterns
- **Static routing** — the workflow step decides: "classify" → fast model, "draft legal reply" → frontier model. Simple and predictable; start here.
- **Classifier routing** — a cheap model (or embedding classifier) labels each request's difficulty/intent, then dispatches.
- **Cascade (escalation)** — try the cheap model first; escalate to the frontier model only when output **fails validation**, confidence is low, or a guardrail trips. Validation must be *objective* (schema check, unit test, grounded-citation check) or the cascade quietly passes bad answers.
- **Fallback** — on provider outage or 429, fail over to an equivalent model from another vendor. Gateways like **LiteLLM**, **OpenRouter** or a cloud AI gateway give you one API across providers plus retries, budgets and logging.

### Lock-in hygiene
Keep prompts, tool schemas and evals provider-neutral where you can, isolate vendor SDK calls behind one interface, and store model IDs and prices in configuration — they change every few months.
''',
  flow: FlowDiagram(
    title: 'Cascade router with validation',
    diagram: r'''
 request
    │
    ▼
 ┌─────────────┐  simple   ┌────────────┐
 │ classifier  ├──────────►│ fast model │
 │ (cheap)     │           └─────┬──────┘
 └─────┬───────┘                 ▼
       │ complex          ┌────────────┐
       │                  │ validate:  │
       │        fail ┌────┤ schema +   │
       ▼             │    │ grounding  │
 ┌─────────────┐◄────┘    └─────┬──────┘
 │  frontier   │                │ pass
 │  model      │                ▼
 └─────┬───────┘          ┌──────────┐
       └─────────────────►│ response │
                          └──────────┘''',
    caption: 'Escalate only on objective failure signals, and log every escalation to tune the router.',
  ),
  code: [
    CodeSample(
      title: 'Provider-neutral cascade with LiteLLM',
      language: 'python',
      filename: 'router.py',
      code: r'''
import json
from litellm import completion
from pydantic import BaseModel, ValidationError

FAST = "anthropic/claude-haiku-5-5"
FRONTIER = "anthropic/claude-opus-5-5"
LOCAL = "ollama/qwen3:8b"  # PII-sensitive traffic never leaves the box

class Triage(BaseModel):
    intent: str          # e.g. "refund", "shipping", "technical"
    urgency: int         # 1..5
    needs_human: bool

SYSTEM = (
    "Classify the support ticket. Reply with JSON only: "
    '{"intent": str, "urgency": 1-5, "needs_human": bool}'
)

def ask(model: str, ticket: str) -> Triage:
    resp = completion(
        model=model,
        messages=[{"role": "system", "content": SYSTEM},
                  {"role": "user", "content": ticket}],
        max_tokens=200,
    )
    return Triage.model_validate_json(resp.choices[0].message.content)

def triage(ticket: str, contains_pii: bool) -> tuple[Triage, str]:
    if contains_pii:
        return ask(LOCAL, ticket), LOCAL
    try:
        result = ask(FAST, ticket)
        if 1 <= result.urgency <= 5:
            return result, FAST
    except (ValidationError, json.JSONDecodeError):
        pass  # objective failure → escalate
    return ask(FRONTIER, ticket), FRONTIER
''',
      note: 'Log which tier answered; if escalations exceed ~15%, improve the fast-tier prompt or schema.',
    ),
  ],
  pitfalls: [
    'Choosing a model from a public leaderboard instead of an eval on your own data.',
    'Comparing price per call instead of cost per successful task (retries and escalations included).',
    'Cascades that escalate on the model\'s self-reported confidence, which is poorly calibrated.',
    'Hard-coding model IDs across the codebase, making every model upgrade a risky refactor.',
    'Self-hosting open weights to "save money" at low volume — GPUs idle most of the day cost more than API calls.',
  ],
  takeaways: [
    'Use the cheapest model that passes your eval for each task, not one model for everything.',
    'Frontier for planning and judgment, fast tier for volume, open weights for data control.',
    'Start with static routing; add classifier or cascade routing when volume justifies it.',
    'Escalate on objective signals: schema failures, failed tests, missing citations.',
    'Keep model IDs and prices in config and re-run evals whenever a new model ships.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'A cascade sends requests to a fast model and escalates to a frontier model when needed. Which escalation trigger is most reliable?',
      options: [
        'The fast model says it is "not confident"',
        'The response fails Pydantic schema validation or a grounding check',
        'The request is longer than 50 words',
        'A random 10% sample',
      ],
      answer: 1,
      explanation:
          'Objective, machine-checkable failures (schema, tests, citation checks) are reliable. Self-reported confidence is poorly calibrated.',
    ),
    QuizQuestion(
      prompt: 'A hospital needs summarisation of patient notes that must never leave its network. Best tier?',
      options: [
        'Frontier API model with temperature 0',
        'Fast API model with prompt caching',
        'Open-weights model served on its own infrastructure (e.g. vLLM)',
        'Any model, as long as outputs are encrypted',
      ],
      answer: 2,
      explanation:
          'Data-residency constraints point to self-hosted open-weights models; encryption of outputs does not stop inputs reaching a third party.',
    ),
    QuizQuestion(
      prompt: 'Model A costs \$0.002/call with 70% success; model B costs \$0.005/call with 98% success, and failures need a \$0.05 human review. Which is cheaper per ticket?',
      options: [
        'Model A',
        'Model B',
        'They cost the same',
        'It cannot be determined without latency data',
      ],
      answer: 1,
      explanation:
          'Cost per successful task includes failure handling. A: \$0.002 + 0.30 × \$0.05 = \$0.017. B: \$0.005 + 0.02 × \$0.05 = \$0.006, so B is almost 3× cheaper.',
    ),
  ],
);

// ---------------------------------------------------------------------------
const _l3 = Lesson(
  id: 'm1-l3',
  title: 'Structured Outputs & JSON Schema Enforcement',
  summary: 'From "please reply in JSON" to constrained decoding with Pydantic, Zod and strict schemas.',
  minutes: 20,
  xp: 60,
  concept: r'''
## Automations need data, not prose

Downstream code can't `if` on a paragraph. Every LLM step that feeds another system should return **typed, validated data**. There are three levels of enforcement:

1. **Prompt-only** — "Reply with JSON". Works most of the time; fails in production with markdown fences, trailing commas, missing keys, or chatty preambles.
2. **JSON mode** — the API guarantees *syntactically valid JSON*, but not *your* shape.
3. **Schema-constrained (structured outputs / strict mode)** — the provider compiles your JSON Schema into a grammar and masks invalid tokens during decoding. The output is guaranteed to parse **and** match the schema. Use this whenever the provider supports it.

### JSON Schema rules that bite
Strict modes support a *subset* of JSON Schema. Typical constraints:
- Every object needs `"additionalProperties": false`.
- All properties listed in `required`; model optional fields as a union with `null` (`"type": ["string", "null"]`).
- Limited support for `pattern`, `format`, `minLength` and numeric bounds — validate those yourself afterwards.
- Recursive schemas and huge enums can be slow to compile or rejected.

### Pydantic and Zod: one source of truth
Define the shape once in code; derive the JSON Schema; validate the response back into a typed object.
- **Python:** `class Lead(BaseModel)` → `Lead.model_json_schema()` → `Lead.model_validate_json(text)`. SDKs accept the class directly (Anthropic `messages.parse(output_format=Lead)`, OpenAI `responses.parse(text_format=Lead)`), and libraries like **Instructor** add validate-and-retry loops for any provider.
- **TypeScript:** a `z.object({...})` schema with helpers like `zodTextFormat` gives you a typed `output_parsed`.

### Designing schemas the model fills well
- **Enums over free text** for anything you branch on: `Literal["refund", "shipping", "other"]`.
- **Field descriptions are prompts** — `Field(description="ISO-4217 code, e.g. USD")` measurably improves accuracy.
- **Order matters**: put a short `reasoning` field *before* the decision field if you want the model to think first (fields are generated in order).
- **Allow "unknown"**: give the model a legitimate `null`/`"unknown"` path, otherwise it will invent a value to satisfy the schema.
- Keep nesting shallow and arrays bounded.

### Validation is still your job
Constrained decoding guarantees *shape*, not *truth*. Add semantic checks (does the email domain exist in the CRM? is the date in the future?) and, on failure, retry once with the validation error fed back to the model — then route to a human.

### Tool calling is structured output too
A tool definition is a JSON Schema for the arguments. Strict tool schemas (`strict: true`) give the same guarantee for tool inputs — essential when a tool issues refunds or writes to a database (Module 5).
''',
  flow: FlowDiagram(
    title: 'Schema-first extraction pipeline',
    diagram: r'''
 Pydantic / Zod model (source of truth)
        │ .model_json_schema()
        ▼
 ┌──────────────────────┐
 │ LLM + strict schema  │ constrained
 │ (grammar-masked)     │ decoding
 └──────────┬───────────┘
            ▼ guaranteed shape
 ┌──────────────────────┐   fail
 │ semantic validation  ├────────┐
 │ (business rules)     │        ▼
 └──────────┬───────────┘  retry once with
            │ pass         error → else HITL
            ▼
   typed object → CRM / DB / next step''',
  ),
  code: [
    CodeSample(
      title: 'Python: Pydantic model enforced by the Claude API',
      language: 'python',
      filename: 'extract_lead.py',
      code: r'''
from typing import Literal, Optional
import anthropic
from pydantic import BaseModel, Field

class Lead(BaseModel):
    company: str = Field(description="Legal or trading name of the company")
    contact_email: Optional[str] = Field(
        description="Work email if present, else null — never invent one")
    budget_usd: Optional[int] = Field(description="Stated budget in USD, else null")
    intent: Literal["demo", "pricing", "support", "partnership", "other"]
    reasoning: str = Field(description="One sentence citing the email text")
    score: int = Field(description="Purchase intent 1 (cold) to 5 (ready to buy)")

client = anthropic.Anthropic()

def extract(email_body: str) -> Lead:
    response = client.messages.parse(
        model="claude-haiku-5-5",
        max_tokens=1024,
        system="Extract sales-lead data from inbound emails.",
        messages=[{"role": "user", "content": email_body}],
        output_format=Lead,   # schema-constrained decoding
    )
    lead = response.parsed_output   # a validated Lead instance
    if not 1 <= lead.score <= 5:    # semantic check the schema can't express
        raise ValueError(f"score out of range: {lead.score}")
    return lead
''',
    ),
    CodeSample(
      title: 'TypeScript: Zod schema with the OpenAI Responses API',
      language: 'typescript',
      filename: 'extractLead.ts',
      code: r'''
import OpenAI from "openai";
import { zodTextFormat } from "openai/helpers/zod";
import { z } from "zod";

const Lead = z.object({
  company: z.string(),
  contactEmail: z.string().nullable(),       // optional = nullable in strict mode
  intent: z.enum(["demo", "pricing", "support", "partnership", "other"]),
  score: z.number().int().describe("Purchase intent 1-5"),
});
type Lead = z.infer<typeof Lead>;

const client = new OpenAI();

export async function extractLead(email: string): Promise<Lead> {
  const resp = await client.responses.parse({
    model: "gpt-5-mini",
    input: [
      { role: "system", content: "Extract sales-lead data from inbound emails." },
      { role: "user", content: email },
    ],
    text: { format: zodTextFormat(Lead, "lead") },
  });
  if (!resp.output_parsed) throw new Error("model refused or returned nothing");
  return resp.output_parsed;
}
''',
    ),
  ],
  pitfalls: [
    'Relying on "respond in JSON" prompts in production; one markdown fence breaks the pipeline.',
    'Making every field required with no null/"unknown" option, which forces the model to hallucinate values.',
    'Assuming schema-valid means correct — constrained decoding guarantees shape, not truth.',
    'Using free-text fields for values your code branches on instead of enums.',
    'Putting the decision field before the reasoning field when you want the model to reason first.',
  ],
  takeaways: [
    'Prefer schema-constrained decoding (structured outputs / strict tools) over JSON mode or prompting.',
    'Define the schema once in Pydantic or Zod and derive everything from it.',
    'Field descriptions and enums are part of your prompt — write them carefully.',
    'Always provide a legitimate null/unknown path for missing information.',
    'Layer semantic validation on top and retry once with the error before escalating.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'An extraction schema requires `phone: string`. Emails often lack a phone number. What happens and what is the fix?',
      options: [
        'The API errors; switch to JSON mode',
        'The model may invent a plausible number; make it nullable and describe "null if absent"',
        'The field is silently omitted; nothing to fix',
        'The model returns an empty string; use regex to detect it',
      ],
      answer: 1,
      explanation:
          'A required non-null field pressures the model to fabricate. Allow null and say so in the field description.',
    ),
    QuizQuestion(
      prompt: 'What does schema-constrained decoding (strict structured outputs) guarantee?',
      options: [
        'The output is factually correct',
        'The output parses and conforms to the provided JSON Schema',
        'The output is identical across runs',
        'The output contains no PII',
      ],
      answer: 1,
      explanation:
          'Constrained decoding masks invalid tokens so output matches the schema. Truth, determinism and safety still need separate checks.',
    ),
    QuizQuestion(
      prompt: 'In many strict modes, how do you express an optional field?',
      options: [
        'Leave it out of `required`',
        'Add `"optional": true`',
        'Keep it in `required` and allow null, e.g. `"type": ["string", "null"]`',
        'Use `"default": null` only',
      ],
      answer: 2,
      explanation:
          'Strict modes commonly require every property to be listed in required, so optionality is modelled as a nullable type.',
    ),
  ],
);

// ---------------------------------------------------------------------------
const _l4 = Lesson(
  id: 'm1-l4',
  title: 'APIs, Webhooks, Auth, Rate Limits & Backoff',
  summary: 'The HTTP plumbing under every automation: REST, OAuth2, signed webhooks, 429s and jittered retries.',
  minutes: 22,
  xp: 60,
  concept: r'''
## Every automation is an HTTP conversation

### REST essentials
Resources are nouns (`/customers/42`), verbs are HTTP methods: `GET` (read, safe), `POST` (create/act, **not** idempotent), `PUT` (replace, idempotent), `PATCH` (partial update), `DELETE` (idempotent). Status codes drive your retry logic:

| Code | Meaning | Retry? |
|---|---|---|
| 400 / 422 | Bad request / validation | No — fix the payload |
| 401 / 403 | Unauthenticated / forbidden | No — refresh token or fix scopes |
| 404 | Not found | No |
| 409 | Conflict | Maybe, after re-reading state |
| 429 | Rate limited | **Yes**, after `Retry-After` |
| 500 / 502 / 503 / 504 | Server / gateway | **Yes**, with backoff |

### Authentication patterns
- **API key / Bearer token** — `Authorization: Bearer <token>`. Server-to-server, simplest. Store in a secrets manager, never in prompts, code or logs.
- **OAuth2 Authorization Code + PKCE** — when acting *on behalf of a user* (their Gmail, their HubSpot). You get a short-lived **access token** and a long-lived **refresh token**; refresh before expiry and handle revocation.
- **OAuth2 Client Credentials** — machine-to-machine access to an API you're registered with.
- Request **least-privilege scopes**: an agent that reads calendars should not hold `calendar.events.write`.

### Webhooks: APIs calling you
Instead of polling, the provider POSTs events to your URL. Production rules:
1. **Verify the signature** — providers sign the raw body with HMAC-SHA256 using a shared secret (e.g. Stripe's `Stripe-Signature: t=…,v1=…`). Compare with a constant-time function and reject stale timestamps (replay protection).
2. **Acknowledge fast** — return `2xx` within a few seconds, then process asynchronously on a queue. Slow handlers trigger provider retries.
3. **Deduplicate** — delivery is *at-least-once*. Store processed event IDs and skip repeats.
4. **Don't trust ordering** — events can arrive out of order; re-fetch current state when it matters.

### Rate limits
LLM APIs limit **requests per minute (RPM)** and **tokens per minute (TPM)**, often separately for input and output. Read the `retry-after` and `x-ratelimit-remaining-*` headers. Smooth bursts with a client-side token bucket or a queue rather than hammering until 429s pile up.

### Exponential backoff with full jitter
Retry transient failures with `sleep = random(0, min(cap, base × 2^attempt))`. Exponential growth gives the server room to recover; **jitter** prevents a thundering herd of clients retrying in lockstep. Always honour `Retry-After` when present, cap attempts (3–6), and only retry operations that are **idempotent** — or make them idempotent with an **idempotency key** header so a retried `POST /refunds` doesn't refund twice.
''',
  flow: FlowDiagram(
    title: 'Production webhook receiver',
    diagram: r'''
 Provider ──POST /webhooks/stripe──► API
                                     │
            ┌────────────────────────┤
            ▼                        │
  verify HMAC(raw body)  bad ► 400   │
            │ ok                     │
  event.id seen? ── yes ► 200 (dup)  │
            │ no                     │
  enqueue(event) ─► 200 in < 3 s     │
            │
            ▼  async worker
  re-fetch state → act → mark done
            │ transient error
            ▼
  retry: backoff + jitter, max N''',
  ),
  code: [
    CodeSample(
      title: 'Retry with full jitter, honouring Retry-After',
      language: 'python',
      filename: 'http_retry.py',
      code: r'''
import random
import time
import httpx

RETRYABLE = {429, 500, 502, 503, 504}

def request_with_retry(method: str, url: str, *, max_attempts: int = 5,
                       base: float = 0.5, cap: float = 30.0, **kwargs) -> httpx.Response:
    for attempt in range(max_attempts):
        try:
            resp = httpx.request(method, url, timeout=30, **kwargs)
        except (httpx.ConnectError, httpx.ReadTimeout):
            resp = None  # network blip: retryable
        if resp is not None and resp.status_code not in RETRYABLE:
            resp.raise_for_status()      # 4xx like 400/401/403 fail fast
            return resp
        if attempt == max_attempts - 1:
            raise RuntimeError(f"gave up after {max_attempts} attempts: {url}")
        retry_after = resp.headers.get("retry-after") if resp is not None else None
        if retry_after and retry_after.isdigit():
            delay = float(retry_after)
        else:
            delay = random.uniform(0, min(cap, base * 2 ** attempt))  # full jitter
        time.sleep(delay)

# Make the POST safe to retry: the server dedupes on the key.
request_with_retry(
    "POST", "https://api.stripe.com/v1/refunds",
    headers={"Authorization": "Bearer sk_live_from_secret_manager",
             "Idempotency-Key": "refund-order-8812"},
    data={"payment_intent": "pi_123"},
)
''',
    ),
    CodeSample(
      title: 'Verify a signed webhook (FastAPI)',
      language: 'python',
      filename: 'webhooks.py',
      code: r'''
import hashlib, hmac, os, time
from fastapi import FastAPI, Header, HTTPException, Request

app = FastAPI()
SECRET = os.environ["WEBHOOK_SECRET"].encode()
seen_ids: set[str] = set()  # use Redis/DB in production

@app.post("/webhooks/orders")
async def orders(request: Request, x_signature: str = Header(...),
                 x_timestamp: str = Header(...)):
    raw = await request.body()                     # sign the RAW bytes
    if abs(time.time() - int(x_timestamp)) > 300:  # replay window: 5 min
        raise HTTPException(400, "stale timestamp")
    expected = hmac.new(SECRET, f"{x_timestamp}.".encode() + raw,
                        hashlib.sha256).hexdigest()
    if not hmac.compare_digest(expected, x_signature):
        raise HTTPException(400, "bad signature")
    event = await request.json()
    if event["id"] in seen_ids:                    # at-least-once delivery
        return {"status": "duplicate"}
    seen_ids.add(event["id"])
    # enqueue(event)  → process in a worker, respond now
    return {"status": "accepted"}
''',
    ),
  ],
  pitfalls: [
    'Retrying 400/401/422 errors in a loop — they will never succeed and they burn rate limit.',
    'Retrying non-idempotent POSTs without an idempotency key, causing duplicate charges or emails.',
    'Verifying webhook signatures against re-serialised JSON instead of the raw request body.',
    'Doing slow LLM work inside the webhook handler, causing provider timeouts and duplicate deliveries.',
    'Pasting API keys into prompts, n8n expressions or logs where they leak.',
  ],
  takeaways: [
    'Status codes decide retries: 429 and 5xx yes, other 4xx no.',
    'Use OAuth2 with least-privilege scopes when acting for a user; refresh tokens proactively.',
    'Webhooks: verify the signature, ack fast, dedupe by event id, process async.',
    'Exponential backoff with full jitter plus Retry-After prevents thundering herds.',
    'Idempotency keys turn dangerous retries into safe ones.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'Your workflow receives 403 Forbidden from the HubSpot API. What should the retry policy do?',
      options: [
        'Retry with exponential backoff',
        'Retry immediately three times',
        'Fail fast and alert — check token scopes/permissions',
        'Switch to polling',
      ],
      answer: 2,
      explanation: '403 is a permission problem, not a transient failure. Retrying cannot fix missing scopes.',
    ),
    QuizQuestion(
      prompt: 'Why add random jitter to exponential backoff?',
      options: [
        'To make retries faster on average',
        'To stop many clients retrying in synchronised waves that overload the server again',
        'Because Retry-After headers are unreliable',
        'To bypass rate limits',
      ],
      answer: 1,
      explanation:
          'Without jitter, clients that failed together retry together. Randomising spreads the load (avoiding a thundering herd).',
    ),
    QuizQuestion(
      prompt: 'A payment provider delivers the same webhook event twice. Which design handles this correctly?',
      options: [
        'Process both; providers never send duplicates intentionally',
        'Return 500 on the second delivery',
        'Store processed event IDs and skip events already handled',
        'Disable webhook retries in the provider dashboard',
      ],
      answer: 2,
      explanation: 'Webhooks are at-least-once. Idempotent handling keyed by event id is the standard defence.',
    ),
  ],
);
