import 'models.dart';

const module06 = CurriculumModule(
  number: 6,
  id: 'm6',
  title: 'AI Agent Design Patterns & Frameworks',
  tagline: 'Know when not to build an agent — and how to build one properly when you should.',
  summary:
      'Decide between workflows and agents, apply the core agentic patterns, then build with the '
      '2026 stack: LangGraph for controllable graphs, CrewAI for role-based crews, PydanticAI for '
      'type-safe agents, and the provider-native SDKs from OpenAI, Anthropic, Google and Microsoft.',
  axis: SkillAxis.agents,
  level: Level.advanced,
  outcomes: [
    'Justify workflow vs agent designs with cost, latency, risk and verifiability.',
    'Apply ReAct, plan-and-execute, reflection, routing, parallelisation and HITL.',
    'Build stateful LangGraph graphs with checkpointers and human interrupts.',
    'Choose between CrewAI, PydanticAI and provider SDKs for a given job.',
  ],
  lessons: [_l1, _l2, _l3, _l4, _l5, _l6],
);

// ---------------------------------------------------------------------------
const _l1 = Lesson(
  id: 'm6-l1',
  title: 'Workflows vs Agents',
  summary: 'Deterministic control vs model-driven control, and a checklist for when NOT to use an agent.',
  minutes: 15,
  xp: 50,
  concept: r'''
## Two kinds of agentic systems

A widely used distinction (popularised by Anthropic's *Building Effective Agents*):
- **Workflows** — LLMs and tools orchestrated through **predefined code paths**. Your code decides what happens next.
- **Agents** — the **LLM dynamically decides** its own steps and tool calls in a loop until it judges the task done.

It's a spectrum: single call → prompt chain → router → orchestrator-workers → fully autonomous agent. Each step right adds flexibility and also cost, latency, variance and debugging difficulty.

### Start simple
Most production "AI agents" that make money are **workflows with one or two smart steps**. Try, in order: a single well-prompted call with retrieval → a chain or router → an agent. Only move right when evaluation shows the simpler design can't reach the quality bar.

### When NOT to use an agent
- The steps are **known in advance** (invoice processing, lead scoring) → workflow.
- You need **auditability and compliance**: "why did it do that?" must have a deterministic answer.
- **Latency budget** is tight (< 2–3 s) — agent loops take many round trips.
- **Cost per task** must be low and predictable at high volume.
- **Errors are expensive and hard to detect** (payments, legal filings) without strong verification.

### When an agent earns its cost
- The path is **open-ended** and can't be enumerated (research, debugging, multi-system investigations).
- The task is **valuable** enough to justify extra tokens and time.
- Results are **verifiable** — tests pass, citations check out, a human reviews — so mistakes are caught.
- The environment gives **feedback** each step (tool results, test output) the model can act on.

### The pragmatic hybrid
A **deterministic skeleton with agentic nodes**: code handles intake, validation, permissions and side effects; an agent handles the one genuinely open-ended step (e.g. "investigate why this order failed") with a bounded tool set and iteration cap; the result passes back through deterministic checks and, if risky, human approval. This is how LangGraph-style graphs are usually used in production.

### Agent design principles
Keep the tool set small and well documented, show the model its environment's feedback, cap iterations and budget, log every step (trace), and design **stopping conditions** explicitly — "done" must be checkable, not vibes.
''',
  flow: FlowDiagram(
    title: 'Choosing the level of autonomy',
    diagram: r'''
 Are the steps known in advance?
   ├─ yes → WORKFLOW (chain / router)
   │         + LLM only where needed
   └─ no
       │
 Is the outcome verifiable
 (tests, citations, review)?
   ├─ no  → workflow + human in loop
   └─ yes
       │
 Does value justify cost/latency?
   ├─ no  → simplify scope
   └─ yes → AGENT: bounded tools,
             max iterations, traces,
             deterministic guards
             around side effects''',
  ),
  code: [
    CodeSample(
      title: 'Same task, two designs: workflow (code decides) vs agent (model decides)',
      language: 'python',
      filename: 'workflow_vs_agent.py',
      code: r'''
# ---- WORKFLOW: predictable, cheap, auditable -----------------------------
def handle_ticket_workflow(ticket: str) -> str:
    triage = classify(ticket)                    # 1 fast-model call, enum output
    if triage.intent == "order_status":
        order = orders_api.get(triage.order_id)  # deterministic tool call
        return draft_reply(ticket, facts=order)  # 1 call
    if triage.intent == "refund":
        return open_refund_case(ticket)          # human approves refunds
    return route_to_human(ticket)

# ---- AGENT: flexible, for open-ended investigations ----------------------
def investigate_failed_payment_agent(case_id: str) -> str:
    return run_agent(
        goal=f"Find the root cause of failed payment in case {case_id} and "
             "propose a fix. Stop when you can cite evidence for the cause.",
        tools=[search_logs, get_payment_events, get_customer, get_recent_deploys],
        max_iterations=12,                       # bounded autonomy
        budget_usd=0.50,
        require_approval_for=[],                 # read-only tools only
    )
''',
      note: 'The workflow costs ~2 calls per ticket; the agent may take 5–15 — reserve it for problems that need it.',
    ),
  ],
  pitfalls: [
    'Building an autonomous agent for a process that is really a fixed sequence of steps.',
    'No explicit, checkable stopping condition, so agents stop too early or loop.',
    'Letting an agent perform irreversible side effects without deterministic guards or approval.',
    'Skipping evaluation of the simpler baseline before adding autonomy.',
    'Calling every LLM feature an "agent" in proposals, setting the wrong client expectations.',
  ],
  takeaways: [
    'Workflows: code controls the path. Agents: the model controls the path.',
    'Start with the simplest design that passes your eval; add autonomy only when needed.',
    'Agents fit open-ended, valuable, verifiable tasks with environmental feedback.',
    'Production systems are usually deterministic skeletons with bounded agentic nodes.',
    'Cap iterations and budget, trace every step, and define "done" precisely.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'A client wants to process 20k invoices/day: extract fields, validate against POs, post to the ERP. Best design?',
      options: [
        'A fully autonomous multi-agent system',
        'A workflow: structured extraction + deterministic validation + exception queue for humans',
        'A ReAct agent with web search',
        'A chatbot',
      ],
      answer: 1,
      explanation: 'Known steps, high volume and audit needs favour a deterministic workflow with an LLM only for extraction.',
    ),
    QuizQuestion(
      prompt: 'Which property makes a task a good fit for an agent?',
      options: [
        'It must respond in under one second',
        'The steps are open-ended and the result can be verified (tests, citations, review)',
        'It runs millions of times a day at minimal cost',
        'Every step is identical each time',
      ],
      answer: 1,
      explanation: 'Agents shine when the path can\'t be enumerated and mistakes can be detected.',
    ),
    QuizQuestion(
      prompt: 'What is a "deterministic skeleton with agentic nodes"?',
      options: [
        'An agent that writes its own code',
        'Code-controlled flow for intake, checks and side effects, with bounded agents only for open-ended steps',
        'A workflow with no LLM calls',
        'Multiple agents voting on every decision',
      ],
      answer: 1,
      explanation: 'It combines the predictability of workflows with agent flexibility exactly where needed.',
    ),
  ],
);

// ---------------------------------------------------------------------------
const _l2 = Lesson(
  id: 'm6-l2',
  title: 'Core Agentic Patterns',
  summary: 'ReAct, plan-and-execute, reflection/critique, routing, parallelisation, orchestrator-workers and HITL.',
  minutes: 22,
  xp: 70,
  concept: r'''
## The pattern library

### ReAct (Reason + Act)
The model alternates **thought → action (tool call) → observation (result)** until done. This is the default loop behind modern tool-calling agents. Strengths: adaptive, simple. Weaknesses: myopic (one step at a time), can loop, cost grows with steps. Mitigate with iteration caps, loop detection and good tool feedback.

### Plan-and-Execute
A **planner** produces an explicit multi-step plan; an **executor** (often a cheaper model or deterministic code) runs steps; a **re-planner** revises the plan when results surprise it. Better for long tasks: the plan is inspectable (and approvable), and execution can be parallel and cheaper.

### Reflection / Critique (evaluator-optimizer)
A **generator** produces a draft; a **critic** evaluates it against explicit criteria and returns specific feedback; the generator revises — repeat until the critic passes or N rounds. Works when criteria are clear and checkable (tests, rubric, schema). The critic should use *different* signals than the generator: run the tests, check citations, use a different prompt or model — self-review with the same prompt often rubber-stamps.

### Routing
Classify the input, then dispatch to a specialised prompt, model or sub-agent (refunds vs tech support vs sales). Separation of concerns: each route is simpler and testable, and you can send easy routes to cheap models.

### Parallelisation
- **Sectioning** — split independent subtasks and run them concurrently (analyse 5 documents, then merge).
- **Voting** — run the same task several times or with different prompts and aggregate (majority vote for classification, any-flag for safety review) to raise reliability.

### Orchestrator-workers
A central LLM **dynamically decomposes** the task, delegates subtasks to workers (often in parallel, each with a clean context) and synthesises their results. Unlike sectioning, the subtasks aren't known up front. This is the shape of most "deep research" and multi-agent systems.

### Human-in-the-loop (HITL)
Pause the agent at defined points for a human to **approve, edit or reject**: before irreversible tool calls (refunds, emails to customers, production deploys), when confidence is low, or when a policy threshold is crossed (amount > $50). Implement with durable state (checkpointers) so the run can wait hours for approval and resume exactly where it stopped.

### Combining patterns
Real systems compose them: *route* the request → *plan* → execute steps with *ReAct* workers in *parallel* → *critique* the synthesis → *HITL* approval before sending.
''',
  flow: FlowDiagram(
    title: 'Patterns composed in one system',
    diagram: r'''
 input ─► ROUTER ─┬─► simple: 1 call
                  │
                  ▼ complex
             PLANNER (plan v1)
                  │
       ┌──────────┼──────────┐   PARALLEL
       ▼          ▼          ▼   workers
   [ReAct w1] [ReAct w2] [ReAct w3]
       └──────────┼──────────┘
                  ▼
           SYNTHESISER draft
                  │
           CRITIC ── fail ─► revise (≤3)
                  │ pass
                  ▼
          HITL approve? ─► act / send''',
  ),
  code: [
    CodeSample(
      title: 'Evaluator-optimizer loop + parallel sectioning (async)',
      language: 'python',
      filename: 'patterns.py',
      code: r'''
import asyncio
import anthropic
from pydantic import BaseModel

client = anthropic.AsyncAnthropic()

async def ask(model: str, system: str, user: str) -> str:
    r = await client.messages.create(model=model, max_tokens=4000, system=system,
                                     messages=[{"role": "user", "content": user}])
    return "".join(b.text for b in r.content if b.type == "text")

class Critique(BaseModel):
    passed: bool
    issues: list[str]

async def critique(draft: str, criteria: str) -> Critique:
    r = await client.messages.parse(
        model="claude-haiku-5-5", max_tokens=1500,
        system="You are a strict reviewer. Fail the draft if ANY criterion is unmet.",
        messages=[{"role": "user",
                   "content": f"<criteria>{criteria}</criteria>\n<draft>{draft}</draft>"}],
        output_format=Critique)
    return r.parsed_output

async def reflect_loop(task: str, criteria: str, max_rounds: int = 3) -> str:
    draft = await ask("claude-opus-5-5", "Write the requested deliverable.", task)
    for _ in range(max_rounds):
        review = await critique(draft, criteria)
        if review.passed:
            return draft
        draft = await ask("claude-opus-5-5", "Revise the draft to fix every issue.",
                          f"{task}\n\n<draft>{draft}</draft>\n<issues>"
                          + "\n".join(review.issues) + "</issues>")
    return draft  # best effort after N rounds — flag for human review

async def analyse_documents(docs: list[str]) -> str:
    # Sectioning: independent analyses run concurrently, then one synthesis.
    notes = await asyncio.gather(*[
        ask("claude-haiku-5-5", "Extract risks with quotes.", d) for d in docs])
    return await ask("claude-opus-5-5", "Synthesise a ranked risk summary.",
                     "\n\n".join(notes))
''',
    ),
  ],
  pitfalls: [
    'Using the same model and prompt as both generator and critic, which mostly rubber-stamps.',
    'Reflection loops with vague criteria ("make it better") and no round limit.',
    'Running dependent steps "in parallel" and merging inconsistent results.',
    'HITL implemented with in-memory state that is lost while waiting for the approver.',
    'Plans that are never revisited after a step fails or returns surprising data.',
  ],
  takeaways: [
    'ReAct is the default tool loop; plan-and-execute adds structure for long tasks.',
    'Reflection works when criteria are explicit and the critic uses independent signals.',
    'Routing and parallelisation make systems cheaper, faster and more reliable.',
    'Orchestrator-workers decomposes dynamically — the core of deep-research systems.',
    'HITL needs durable state and clear triggers for approval.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'Which pattern dynamically splits a task into subtasks that are not known in advance?',
      options: ['Routing', 'Sectioning', 'Orchestrator-workers', 'Voting'],
      answer: 2,
      explanation: 'Orchestrator-workers decides the decomposition at runtime; sectioning splits predefined parts.',
    ),
    QuizQuestion(
      prompt: 'A content-moderation step must rarely miss harmful posts. Which parallel pattern raises recall?',
      options: [
        'Sectioning the post into sentences',
        'Voting: run several independent checks and flag if any check flags',
        'Plan-and-execute',
        'Lower temperature only',
      ],
      answer: 1,
      explanation: 'Aggregating multiple independent judgments with an "any flags" rule increases recall for safety-critical checks.',
    ),
    QuizQuestion(
      prompt: 'Why should a critic use different signals than the generator?',
      options: [
        'To reduce cost',
        'Self-review with the same prompt and model tends to approve its own mistakes',
        'Critics must be larger models',
        'It is required by LangGraph',
      ],
      answer: 1,
      explanation: 'Independent evidence — tests, citation checks, a different rubric or model — makes critique meaningful.',
    ),
  ],
);

// ---------------------------------------------------------------------------
const _l3 = Lesson(
  id: 'm6-l3',
  title: 'LangGraph: Stateful, Durable Agent Graphs',
  summary: 'StateGraphs, nodes, conditional edges, reducers, checkpointers, durable execution and HITL interrupts.',
  minutes: 28,
  xp: 80,
  concept: r'''
## Agents as explicit graphs

**LangGraph** (LangChain's low-level orchestration framework, 1.0 since late 2025) models an agent or workflow as a **graph over shared state**. You get the flexibility of loops and branching with the control of explicit structure — ideal for the "deterministic skeleton with agentic nodes" design.

### Core concepts
- **State** — a `TypedDict` (or Pydantic model) shared by all nodes. Fields can have **reducers** that define how updates merge: `messages: Annotated[list, add_messages]` appends instead of overwriting.
- **Nodes** — plain functions `state → partial update` (a dict of changed fields). A node can call an LLM, run tools, or be pure Python.
- **Edges** — `add_edge("a", "b")` for fixed transitions; **conditional edges** `add_conditional_edges("a", router_fn)` where `router_fn(state)` returns the next node's name. `START` and `END` are special nodes. Cycles are allowed — that's how agent loops are built.
- **Compile** — `builder.compile(checkpointer=...)` produces a runnable graph with `invoke`, `stream` and async variants.

### Checkpointers & durable execution
A **checkpointer** saves state after every step, keyed by `thread_id` in the config. Use `InMemorySaver` for tests and **Postgres/SQLite/Redis savers** in production. This gives you:
- **Conversation memory** per thread.
- **Durable execution** — resume after crashes or deploys from the last completed step.
- **Time travel** — inspect history and replay or fork from a past checkpoint.

### Human-in-the-loop with `interrupt`
Inside a node, call `interrupt(payload)` to pause the graph; the payload is surfaced to the caller (returned under `__interrupt__`). Later, resume the same thread with `graph.invoke(Command(resume=value), config)` — `interrupt()` returns `value` and the node continues. Crucially, **the node restarts from its beginning on resume**, so put side effects *after* the interrupt (or in a separate node) to avoid doing them twice.

### More power when you need it
- **Prebuilt agent** — `create_agent` (LangChain 1.0) gives a ready ReAct loop built on LangGraph.
- **Send API** — fan out a node over a list (map-reduce) dynamically.
- **Subgraphs** — compose graphs as nodes for multi-agent systems.
- **Streaming** — stream state updates, LLM tokens or custom events to your UI.
- **Long-term memory** — the Store API (Module 4) alongside checkpointed thread state.
- **Deployment & observability** — LangGraph Platform/Server and LangSmith tracing (Module 7).
''',
  flow: FlowDiagram(
    title: 'Support graph with an approval interrupt',
    diagram: r'''
 START
   │
   ▼
 classify ──(intent?)──┐
   │ refund            │ other
   ▼                   ▼
 check_amount        answer ─► END
   │ > $50
   ▼
 approval  ◄── interrupt() pauses;
   │            state saved by the
   │            checkpointer (thread)
   ├─ rejected ─► answer
   ▼ approved (Command(resume=...))
 issue_refund ─► answer ─► END''',
  ),
  code: [
    CodeSample(
      title: 'LangGraph support graph with checkpointer and HITL interrupt',
      language: 'python',
      filename: 'support_graph.py',
      code: r'''
from typing import Annotated, Literal, TypedDict
from langchain.chat_models import init_chat_model
from langgraph.checkpoint.memory import InMemorySaver   # PostgresSaver in prod
from langgraph.graph import END, START, StateGraph
from langgraph.graph.message import add_messages
from langgraph.types import Command, interrupt
from pydantic import BaseModel

llm = init_chat_model("anthropic:claude-haiku-5-5")

class Triage(BaseModel):
    intent: Literal["refund", "other"]
    amount: float = 0.0

class State(TypedDict):
    messages: Annotated[list, add_messages]   # reducer: append
    intent: str
    amount: float
    approved: bool

def classify(state: State) -> dict:
    t = llm.with_structured_output(Triage).invoke(state["messages"])
    return {"intent": t.intent, "amount": t.amount}

def route(state: State) -> Literal["approval", "issue_refund", "answer"]:
    if state["intent"] != "refund":
        return "answer"
    return "approval" if state["amount"] > 50 else "issue_refund"

def approval(state: State) -> dict:
    # Pauses here. On resume the node re-runs from the top and interrupt()
    # returns the human's decision — so no side effects before this line.
    decision = interrupt({"question": f"Approve refund of ${state['amount']:.2f}?"})
    return {"approved": bool(decision.get("approved"))}

def after_approval(state: State) -> Literal["issue_refund", "answer"]:
    return "issue_refund" if state["approved"] else "answer"

def issue_refund(state: State) -> dict:
    # payments_api.refund(..., idempotency_key=thread_id)  ← side effect lives here
    return {"approved": True}

def answer(state: State) -> dict:
    reply = llm.invoke(state["messages"] + [
        ("system", f"Refund approved: {state.get('approved', False)}. Reply to the customer.")])
    return {"messages": [reply]}

builder = StateGraph(State)
for name, fn in [("classify", classify), ("approval", approval),
                 ("issue_refund", issue_refund), ("answer", answer)]:
    builder.add_node(name, fn)
builder.add_edge(START, "classify")
builder.add_conditional_edges("classify", route)
builder.add_conditional_edges("approval", after_approval)
builder.add_edge("issue_refund", "answer")
builder.add_edge("answer", END)
graph = builder.compile(checkpointer=InMemorySaver())

config = {"configurable": {"thread_id": "ticket-8812"}}
out = graph.invoke({"messages": [("user", "Refund my $120 order ORD-8812")]}, config)
if "__interrupt__" in out:
    print(out["__interrupt__"][0].value)          # show to an approver (Slack etc.)
    out = graph.invoke(Command(resume={"approved": True}), config)
print(out["messages"][-1].content)
''',
    ),
  ],
  pitfalls: [
    'Placing side effects before interrupt() in a node, so they run again on resume.',
    'Forgetting reducers, so each node overwrites the message list instead of appending.',
    'Using InMemorySaver in production and losing every paused approval on restart.',
    'Reusing one thread_id for different conversations or users.',
    'Building a giant single-node "agent" in LangGraph and losing the benefit of explicit structure.',
  ],
  takeaways: [
    'LangGraph = shared state + nodes + (conditional) edges, with cycles allowed.',
    'Reducers control how node updates merge into state.',
    'Checkpointers give per-thread memory, durable execution and time travel.',
    'interrupt() + Command(resume=...) implement HITL; nodes re-run from the top on resume.',
    'Use explicit graphs for production control; prebuilt agents for quick ReAct loops.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'A node sends an email and then calls interrupt() for approval. After resuming, the customer got two emails. Why?',
      options: [
        'The checkpointer duplicated the state',
        'On resume the node re-executes from its start, repeating the email before reaching interrupt()',
        'Command(resume) always runs twice',
        'add_messages duplicated the email',
      ],
      answer: 1,
      explanation: 'Interrupted nodes restart from the beginning. Move side effects after the interrupt or into a later node.',
    ),
    QuizQuestion(
      prompt: 'What does `messages: Annotated[list, add_messages]` do?',
      options: [
        'Limits messages to 10',
        'Defines a reducer so node updates append to the message list instead of replacing it',
        'Encrypts messages',
        'Sends messages to the LLM',
      ],
      answer: 1,
      explanation: 'Reducers define how state updates combine; add_messages appends (and de-duplicates by id).',
    ),
    QuizQuestion(
      prompt: 'Which component lets a paused approval survive a server restart?',
      options: [
        'A persistent checkpointer (e.g. Postgres) keyed by thread_id',
        'A larger context window',
        'The Send API',
        'Conditional edges',
      ],
      answer: 0,
      explanation: 'Durable checkpointers persist graph state between steps, so runs resume after restarts.',
    ),
  ],
);

// ---------------------------------------------------------------------------
const _l4 = Lesson(
  id: 'm6-l4',
  title: 'CrewAI: Role-Based Multi-Agent Crews & Flows',
  summary: 'Agents with roles, tasks with expected outputs, sequential vs hierarchical crews, and event-driven Flows.',
  minutes: 18,
  xp: 60,
  concept: r'''
## Teams of specialised agents

**CrewAI** is a Python framework built around a team metaphor: you define **agents** with roles, give them **tasks**, and a **crew** coordinates execution. It's fast to prototype role-based pipelines — research → analysis → writing — and popular for content, research and sales-ops automations.

### Building blocks
- **Agent** — `role`, `goal`, `backstory` (persona/context), `tools`, `llm`, plus options like `allow_delegation`, `max_iter` and memory. Role and goal text shape behaviour much like a system prompt.
- **Task** — `description`, **`expected_output`** (be concrete: format, length, sections), the assigned `agent`, optional `context` (other tasks whose outputs it needs), and structured outputs via `output_pydantic` / `output_json`.
- **Crew** — the agents + tasks + a **process**:
  - `Process.sequential` — tasks run in order, each output feeding the next. Predictable; the default.
  - `Process.hierarchical` — a manager agent (or `manager_llm`) plans, delegates and validates. More flexible, less predictable, more tokens.
- Projects scaffolded with `crewai create crew <name>` keep agents and tasks in **YAML** (`agents.yaml`, `tasks.yaml`) with `{placeholders}` filled from `kickoff(inputs=...)`.

### Flows: production control
Crews are autonomous; **Flows** add deterministic, event-driven orchestration around them:
- `@start()` marks entry points, `@listen(method)` runs when a step finishes, `@router(method)` returns a label to branch on.
- Typed **state** (a Pydantic model) is shared across steps and can be persisted.
- A flow step can be plain Python, a single LLM call, or a whole crew.

The recommended production shape mirrors LangGraph's: **a Flow as the deterministic skeleton, crews as agentic nodes**.

### When CrewAI fits — and when it doesn't
Great for: role-based content/research pipelines, rapid demos for clients, teams who think in "researcher, analyst, writer". Less ideal when you need fine-grained control over every state transition, complex HITL with long waits, or strict latency — LangGraph or plain code give more control. Either way: concrete `expected_output`s, structured outputs and tracing are what turn a demo crew into a reliable system.
''',
  flow: FlowDiagram(
    title: 'Flow skeleton with a crew node',
    diagram: r'''
 Flow[LeadState]
   │
 @start intake()  ── load lead, score
   │
 @router gate() ──┬─ "nurture" ─► sequence
                  │
                  ▼ "qualified"
 @listen research()
   │  ┌──────── Crew (sequential) ──────┐
   └─►│ Researcher → Analyst → Writer  │
      │ task outputs chain as context  │
      └───────────────┬────────────────┘
                      ▼ output_pydantic
 @listen deliver() ─► CRM note + Slack''',
  ),
  code: [
    CodeSample(
      title: 'A sequential crew with structured output, wrapped in a Flow',
      language: 'python',
      filename: 'lead_research.py',
      code: r'''
from crewai import Agent, Crew, Process, Task
from crewai.flow.flow import Flow, listen, router, start
from crewai_tools import SerperDevTool
from pydantic import BaseModel

class Brief(BaseModel):
    company: str
    summary: str
    pain_points: list[str]
    opening_line: str

researcher = Agent(
    role="B2B Market Researcher",
    goal="Find verifiable, recent facts about {company}",
    backstory="You cite sources and never guess numbers.",
    tools=[SerperDevTool()],
    llm="anthropic/claude-haiku-5-5",
)
writer = Agent(
    role="SDR Copywriter",
    goal="Turn research into a concise, personalised sales brief",
    backstory="You write short, specific, non-salesy copy.",
    llm="anthropic/claude-sonnet-5-5",
)

research = Task(
    description="Research {company}: products, recent news (last 6 months), hiring signals.",
    expected_output="8-12 bullet facts, each with a source URL.",
    agent=researcher,
)
brief = Task(
    description="Write a sales brief for {company} using the research.",
    expected_output="A Brief with 3 pain points and a one-sentence opening line.",
    agent=writer,
    context=[research],
    output_pydantic=Brief,
)
crew = Crew(agents=[researcher, writer], tasks=[research, brief],
            process=Process.sequential)

class LeadState(BaseModel):
    company: str = ""
    score: int = 0
    brief: Brief | None = None

class LeadFlow(Flow[LeadState]):
    @start()
    def intake(self):
        self.state.score = 8          # e.g. from your scoring model

    @router(intake)
    def gate(self):
        return "qualified" if self.state.score >= 7 else "nurture"

    @listen("qualified")
    def run_research(self):
        result = crew.kickoff(inputs={"company": self.state.company})
        self.state.brief = result.pydantic

    @listen("nurture")
    def add_to_nurture(self):
        print(f"{self.state.company} → nurture sequence")

LeadFlow().kickoff(inputs={"company": "Acme Robotics"})
''',
    ),
  ],
  pitfalls: [
    'Vague expected_output values, producing long, inconsistent task results.',
    'Defaulting to hierarchical process for simple linear pipelines, adding cost and unpredictability.',
    'Giving every agent every tool, which confuses tool selection.',
    'Shipping a crew without Flows, typed outputs or tracing and calling it production-ready.',
    'Long backstories full of fluff instead of concrete constraints.',
  ],
  takeaways: [
    'CrewAI = agents (role, goal, backstory, tools) + tasks (expected_output) + crew (process).',
    'Sequential is predictable; hierarchical adds a manager at extra cost.',
    'Flows provide deterministic, event-driven control with typed state.',
    'Use Flows as the skeleton and crews as agentic nodes in production.',
    'Concrete expected outputs and Pydantic outputs make crews reliable.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'Which Task field most improves the consistency of a CrewAI task\'s result?',
      options: ['backstory', 'A concrete expected_output (format, length, sections)', 'verbose=True', 'allow_delegation'],
      answer: 1,
      explanation: 'expected_output defines what "done" looks like for the task, much like an output contract in a prompt.',
    ),
    QuizQuestion(
      prompt: 'In CrewAI, what do Flows add on top of crews?',
      options: [
        'More agents',
        'Deterministic, event-driven orchestration with @start/@listen/@router and typed state',
        'A vector database',
        'Automatic fine-tuning',
      ],
      answer: 1,
      explanation: 'Flows give code-level control around autonomous crews.',
    ),
    QuizQuestion(
      prompt: 'When is Process.hierarchical a reasonable choice?',
      options: [
        'A fixed three-step pipeline',
        'When tasks need dynamic delegation and validation by a manager, and extra cost is acceptable',
        'When latency must be minimal',
        'Never',
      ],
      answer: 1,
      explanation: 'A manager adds flexibility for dynamic work at the cost of tokens and predictability.',
    ),
  ],
);

// ---------------------------------------------------------------------------
const _l5 = Lesson(
  id: 'm6-l5',
  title: 'PydanticAI: Type-Safe Production Agents',
  summary: 'Typed outputs, dependency injection, tools with RunContext, output validation with retries, and testing.',
  minutes: 20,
  xp: 70,
  concept: r'''
## FastAPI-style ergonomics for agents

**PydanticAI**, from the team behind Pydantic, brings type safety and familiar Python patterns to agents. It's model-agnostic (OpenAI, Anthropic, Gemini, Groq, Mistral, Bedrock, Ollama and more) and designed for production services where correctness and testability matter.

### Core ideas
- **`Agent(model, deps_type=..., output_type=..., instructions=...)`** — the agent is a reusable, typed object; your IDE and type checker know what `result.output` is.
- **Structured output** — `output_type` can be a Pydantic model, a union of models, or a primitive; invalid output triggers automatic retries with the validation errors fed back.
- **Dependency injection** — `deps_type` declares what each run needs (DB pool, HTTP client, current user id, feature flags). Pass `deps=` at run time; tools and dynamic prompts receive them via `RunContext[Deps]`. No globals, easy to swap in tests, and naturally multi-tenant.
- **Tools** — `@agent.tool` functions get `ctx: RunContext[Deps]`; `@agent.tool_plain` for tools without context. Signatures and docstrings become the tool schema. Raise **`ModelRetry("message")`** to tell the model what to fix (wrong order id, missing field) instead of crashing.
- **Dynamic system prompts** — `@agent.system_prompt` functions build context per run from deps (customer tier, locale).
- **Output validators** — `@agent.output_validator` enforces business rules the schema can't express (no refund promises, amounts within limits); raise `ModelRetry` to request a fix.
- **Run modes** — `run` (async), `run_sync`, `run_stream` (stream text or partial structured output), plus **usage limits** to cap requests and tokens per run.

### Testing and observability
- Swap the model in tests with `agent.override(model=TestModel())` or a `FunctionModel` that returns scripted responses — deterministic unit tests with **no API calls**.
- Built-in OpenTelemetry instrumentation; **Pydantic Logfire** shows each run, tool call, retry and token count.

### Where it fits
Use PydanticAI for agents embedded in Python backends (FastAPI services, workers) where you want typed contracts, DI and tests. It also offers a graph module and multi-agent delegation, but many teams pair it with plain code or LangGraph for orchestration and use PydanticAI for the individual typed agents.
''',
  flow: FlowDiagram(
    title: 'PydanticAI run with deps and validation',
    diagram: r'''
 agent.run(prompt, deps=Deps(user, db))
        │
        ▼
 @system_prompt(ctx) → per-user context
        │
        ▼
 ┌────────────┐ tool call ┌─────────────┐
 │   model    ├──────────►│ @agent.tool │
 │            │◄──────────┤ ctx.deps.db │
 └─────┬──────┘  result / └─────────────┘
       │         ModelRetry("fix id")
       ▼ output
 validate output_type (Pydantic)
       │ invalid → retry with errors
       ▼
 @output_validator (business rules)
       │
       ▼
 result.output: SupportReply (typed)''',
  ),
  code: [
    CodeSample(
      title: 'Typed support agent with dependency injection, tools and validators',
      language: 'python',
      filename: 'support_agent.py',
      code: r'''
from dataclasses import dataclass
from pydantic import BaseModel, Field
from pydantic_ai import Agent, ModelRetry, RunContext
from pydantic_ai.usage import UsageLimits

class OrdersDB:                                  # your real data access layer
    async def get(self, order_id: str) -> dict | None: ...

@dataclass
class Deps:
    customer_id: str
    db: OrdersDB

class SupportReply(BaseModel):
    reply: str = Field(description="Message to the customer, max 80 words")
    escalate: bool = Field(description="True if a human must take over")

agent = Agent(
    "anthropic:claude-sonnet-5-5",
    deps_type=Deps,
    output_type=SupportReply,
    instructions="You are Acme's support agent. Be concise. Never promise refunds.",
)

@agent.system_prompt
def customer_context(ctx: RunContext[Deps]) -> str:
    return f"The authenticated customer id is {ctx.deps.customer_id}."

@agent.tool
async def get_order(ctx: RunContext[Deps], order_id: str) -> dict:
    """Fetch one of the current customer's orders by id (format ORD-1234)."""
    order = await ctx.deps.db.get(order_id)
    if order is None or order["customer_id"] != ctx.deps.customer_id:
        raise ModelRetry("No such order for this customer. Ask them to confirm the id.")
    return {"status": order["status"], "eta": order["eta"]}

@agent.output_validator
def no_refund_promises(ctx: RunContext[Deps], out: SupportReply) -> SupportReply:
    if "refund" in out.reply.lower() and not out.escalate:
        raise ModelRetry("Refunds need a human: set escalate=true and do not promise one.")
    return out

async def handle(customer_id: str, message: str, db: OrdersDB) -> SupportReply:
    result = await agent.run(message, deps=Deps(customer_id, db),
                             usage_limits=UsageLimits(request_limit=6))
    return result.output
''',
    ),
    CodeSample(
      title: 'Deterministic unit test with no API calls',
      language: 'python',
      filename: 'test_support_agent.py',
      code: r'''
import pytest
from pydantic_ai.models.test import TestModel
from support_agent import Deps, OrdersDB, agent

class FakeDB(OrdersDB):
    async def get(self, order_id):
        return {"customer_id": "c1", "status": "shipped", "eta": "2026-12-02"}

@pytest.mark.anyio
async def test_agent_returns_typed_reply():
    with agent.override(model=TestModel()):        # no network, scripted model
        result = await agent.run("Where is ORD-1042?", deps=Deps("c1", FakeDB()))
    assert isinstance(result.output.escalate, bool)
''',
    ),
  ],
  pitfalls: [
    'Using globals for DB clients and user ids instead of deps, making tests and multi-tenancy painful.',
    'Raising generic exceptions in tools instead of ModelRetry with a corrective message.',
    'Encoding business rules only in the prompt rather than in output validators.',
    'No usage limits, so a confused run makes dozens of requests.',
    'Testing agents only against live models, making CI slow, flaky and expensive.',
  ],
  takeaways: [
    'Agents are typed objects: output_type makes results type-checked and validated.',
    'deps_type + RunContext give clean dependency injection for tools and prompts.',
    'ModelRetry turns tool and validation failures into model self-corrections.',
    'Output validators enforce business rules; usage limits cap runaway runs.',
    'TestModel/FunctionModel enable fast, deterministic unit tests.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'A tool receives an order id belonging to another customer. What is the idiomatic PydanticAI response?',
      options: [
        'Return the order anyway',
        'raise ModelRetry("No such order for this customer...")',
        'Crash the run with ValueError',
        'Print a warning',
      ],
      answer: 1,
      explanation: 'ModelRetry sends corrective feedback to the model so it can ask the user for the right id, without leaking data.',
    ),
    QuizQuestion(
      prompt: 'What problem does deps_type / RunContext solve?',
      options: [
        'Token counting',
        'Passing per-run dependencies (DB, user, clients) to tools and prompts without globals',
        'Streaming output',
        'Choosing a model',
      ],
      answer: 1,
      explanation: 'Dependency injection makes agents testable and safe for multi-tenant use.',
    ),
    QuizQuestion(
      prompt: 'How do you unit-test a PydanticAI agent without calling a real LLM?',
      options: [
        'Set temperature to 0',
        'Use agent.override(model=TestModel()) or a FunctionModel',
        'Mock the internet',
        'It is not possible',
      ],
      answer: 1,
      explanation: 'Test models replace the LLM with deterministic responses so tests are fast and free.',
    ),
  ],
);

// ---------------------------------------------------------------------------
const _l6 = Lesson(
  id: 'm6-l6',
  title: 'Provider-Native Agent SDKs',
  summary: 'OpenAI Agents SDK handoffs, Claude Agent SDK, Google ADK and Microsoft Agent Framework compared.',
  minutes: 22,
  xp: 70,
  concept: r'''
## Batteries included, vendor flavoured

Every major model provider now ships an agent SDK. They are lighter than full orchestration frameworks and integrate tightly with the provider's tools, tracing and hosting.

### OpenAI Agents SDK
Minimal primitives (Python and TypeScript; successor to the experimental Swarm):
- **Agent** — instructions, tools (`@function_tool`), model, optional structured `output_type`.
- **Handoffs** — an agent can transfer the conversation to another agent (exposed to the model as a tool); `handoff_description` tells the router agent when to use each specialist.
- **Guardrails** — input/output guardrail functions that run alongside the agent and can trip a tripwire to stop the run.
- **Sessions** for conversation memory and **built-in tracing** in the OpenAI dashboard. Works with other providers via LiteLLM.

### Claude Agent SDK
The agent harness that powers **Claude Code**, packaged as a library (Python and TypeScript). Instead of only tools you define, you get **built-in tools** — read/write/edit files, bash, grep/glob, web search and fetch — plus the agent loop, automatic context management, **subagents**, **hooks** (run code before/after tool calls), permission modes and **MCP** support (including in-process custom tools). Ideal for agents that operate on files and codebases: coding agents, research agents over documents, ops automation. (For tools-only agents on the raw API, Anthropic's SDKs also offer a tool runner; Anthropic additionally offers hosted agent runtimes.)

### Google Agent Development Kit (ADK)
Open-source, Python/Java/Go, optimised for Gemini but model-agnostic:
- **`Agent` (LlmAgent)** with instructions and tools (plain Python functions become tools).
- **Workflow agents** — `SequentialAgent`, `ParallelAgent`, `LoopAgent` — for deterministic orchestration, and `sub_agents` for delegation.
- `adk web` dev UI with traces, built-in evaluation, and deployment to Vertex AI Agent Engine or Cloud Run. Google also drives the **A2A (Agent2Agent) protocol** for cross-vendor agent interoperability.

### Microsoft Agent Framework
Announced in late 2025 as the **unified successor to AutoGen and Semantic Kernel** (Python and .NET). It combines AutoGen's multi-agent patterns with Semantic Kernel's enterprise features: agents, **graph-based workflows** with checkpointing and HITL, MCP and A2A support, OpenTelemetry, and first-class Azure AI Foundry integration. New Microsoft-stack projects should start here rather than on AutoGen or Semantic Kernel directly.

### How to choose
| Need | Lean towards |
|---|---|
| Multi-specialist routing on OpenAI models | OpenAI Agents SDK (handoffs) |
| Agents that work on files, code, shells | Claude Agent SDK |
| Gemini / Google Cloud, A2A, workflow agents | Google ADK |
| .NET or Azure enterprise estates | Microsoft Agent Framework |
| Provider-neutral control, complex state | LangGraph / PydanticAI |

Keep business logic, tools (ideally as MCP servers) and evals **outside** the SDK so you can switch.
''',
  flow: FlowDiagram(
    title: 'Handoff pattern (OpenAI Agents SDK)',
    diagram: r'''
 user message
      │
      ▼
 ┌──────────────┐  handoff tools:
 │ Triage agent │  transfer_to_billing
 └──┬────────┬──┘  transfer_to_tech
    │        │
    ▼        ▼
 ┌───────┐ ┌──────────┐
 │Billing│ │Tech supp.│ own tools +
 │agent  │ │agent     │ instructions
 └───┬───┘ └────┬─────┘
     └────┬─────┘
          ▼
 final_output + last_agent
 (guardrails + trace around the run)''',
  ),
  code: [
    CodeSample(
      title: 'OpenAI Agents SDK: triage with handoffs',
      language: 'python',
      filename: 'handoffs.py',
      code: r'''
from agents import Agent, Runner, function_tool

@function_tool
def lookup_invoice(invoice_id: str) -> str:
    """Return status and amount for an invoice id like INV-2291."""
    return '{"invoice": "INV-2291", "status": "paid twice", "amount": 49.0}'

billing = Agent(
    name="Billing",
    handoff_description="Invoices, double charges, payment methods, refunds",
    instructions="Resolve billing issues. Refunds over $50 need human approval.",
    tools=[lookup_invoice],
)
tech = Agent(
    name="Tech Support",
    handoff_description="Bugs, outages, API errors, integrations",
    instructions="Diagnose technical issues step by step.",
)
triage = Agent(
    name="Triage",
    instructions="Understand the request and hand off to the right specialist.",
    handoffs=[billing, tech],
)

result = Runner.run_sync(triage, "I was charged twice for INV-2291")
print(result.last_agent.name, "→", result.final_output)
''',
    ),
    CodeSample(
      title: 'Claude Agent SDK: a read-only codebase agent',
      language: 'python',
      filename: 'release_notes_agent.py',
      code: r'''
import asyncio
from claude_agent_sdk import ClaudeAgentOptions, query

async def main() -> None:
    options = ClaudeAgentOptions(
        system_prompt="You write accurate release notes from git history and code.",
        allowed_tools=["Read", "Grep", "Glob"],   # read-only built-in tools
        cwd="/srv/repos/billing-service",
        max_turns=15,
    )
    async for message in query(
        prompt="Summarise user-facing changes in src/ since the v2.3.0 tag "
               "as release notes grouped by Features, Fixes, Breaking.",
        options=options,
    ):
        print(message)

asyncio.run(main())
''',
      note: 'See the Agent SDK docs for hooks, subagents, permission modes and in-process MCP tools.',
    ),
    CodeSample(
      title: 'Google ADK: a tool-using agent',
      language: 'python',
      filename: 'fx_agent/agent.py',
      code: r'''
from google.adk.agents import Agent

def get_exchange_rate(base: str, quote: str) -> dict:
    """Return the latest exchange rate between two ISO-4217 currency codes."""
    rates = {("USD", "AED"): 3.6725, ("EUR", "USD"): 1.08}
    rate = rates.get((base.upper(), quote.upper()))
    if rate is None:
        return {"status": "error", "message": f"No rate for {base}/{quote}"}
    return {"status": "ok", "rate": rate}

root_agent = Agent(
    name="fx_assistant",
    model="gemini-2.5-flash",
    instruction="Answer currency questions. Always call get_exchange_rate; never guess rates.",
    tools=[get_exchange_rate],
)
# Run locally with the dev UI:  adk web
''',
    ),
  ],
  pitfalls: [
    'Locking business logic inside one vendor SDK, making a model switch a rewrite.',
    'Vague handoff_description values, so triage hands off to the wrong specialist.',
    'Giving a Claude Agent SDK agent write/bash tools when the task only needs reading.',
    'Starting new Microsoft-stack projects on AutoGen or Semantic Kernel instead of their successor.',
    'Assuming SDK guardrails replace your own validation and permission checks.',
  ],
  takeaways: [
    'OpenAI Agents SDK: agents, tools, handoffs, guardrails, sessions and tracing.',
    'Claude Agent SDK: the Claude Code harness — built-in file/shell/web tools, subagents, hooks, MCP.',
    'Google ADK: Gemini-optimised agents, workflow agents, dev UI and A2A.',
    'Microsoft Agent Framework: the successor to AutoGen + Semantic Kernel.',
    'Keep tools (MCP), business logic and evals portable across SDKs.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'Which SDK feature transfers a conversation from a triage agent to a specialist agent?',
      options: ['Guardrails', 'Handoffs (OpenAI Agents SDK)', 'Checkpointers', 'Resources'],
      answer: 1,
      explanation: 'Handoffs are exposed to the model as tools that transfer control to another agent.',
    ),
    QuizQuestion(
      prompt: 'You need an agent that reads a repository, greps code and writes a report. Which SDK provides those tools built in?',
      options: ['Google ADK', 'Claude Agent SDK', 'CrewAI', 'Make.com'],
      answer: 1,
      explanation: 'The Claude Agent SDK ships the Claude Code harness with built-in file, search and shell tools.',
    ),
    QuizQuestion(
      prompt: 'What is the Microsoft Agent Framework?',
      options: [
        'A no-code automation tool',
        'The unified successor to AutoGen and Semantic Kernel for Python and .NET',
        'A vector database',
        'An MCP transport',
      ],
      answer: 1,
      explanation: 'It merges AutoGen\'s multi-agent patterns with Semantic Kernel\'s enterprise capabilities.',
    ),
  ],
);
