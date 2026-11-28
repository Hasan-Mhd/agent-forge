import 'models.dart';

const module05 = CurriculumModule(
  number: 5,
  id: 'm5',
  title: 'Tool Calling & Model Context Protocol (MCP)',
  tagline: 'Give models hands: tool schemas, the agent loop, and the open standard that connects them.',
  summary:
      'Master the tool-calling loop (schemas, parallel calls, error recovery), understand MCP\'s '
      'host-client-server architecture, primitives and transports, and build secure MCP servers in '
      'Python (FastMCP) and TypeScript.',
  axis: SkillAxis.tools,
  level: Level.intermediate,
  outcomes: [
    'Implement a robust tool-calling loop with parallel calls and error recovery.',
    'Explain MCP hosts, clients, servers, primitives and stdio vs Streamable HTTP.',
    'Build and test an MCP server with FastMCP and with the TypeScript SDK.',
    'Secure MCP servers with least privilege, input validation and proper credential handling.',
  ],
  lessons: [_l1, _l2, _l3],
);

// ---------------------------------------------------------------------------
const _l1 = Lesson(
  id: 'm5-l1',
  title: 'Function / Tool Calling Mechanics',
  summary: 'Tool schemas, the request-execute-return loop, parallel calls and recovering from tool errors.',
  minutes: 20,
  xp: 60,
  concept: r'''
## The model never runs your code

Tool calling (function calling) lets a model *request* an action. The model reads tool definitions, decides to call one, and emits a structured call — **your application** executes it and sends back the result. The loop:

1. Send the conversation + tool definitions.
2. The model replies with one or more **tool calls** (`tool_use` blocks with an `id`, `name` and JSON `input`) and stops with reason `tool_use`.
3. You validate and execute each call.
4. You append the assistant turn, then a user turn containing a **`tool_result`** for each call, matched by `tool_use_id`.
5. Repeat until the model returns a final answer (`end_turn`) or you hit an iteration limit.

OpenAI, Gemini and others use the same shape with different field names (`tool_calls` / `function_call`). SDK helpers (tool runners) automate the loop, but you must understand it to debug it.

### Anatomy of a good tool definition
- **Name** — verb_noun, unambiguous: `get_order_status`, not `orders`.
- **Description** — the most important field. Say what it does, *when to use it and when not to*, what it returns, and side effects. Write it for a new engineer.
- **Input schema** — JSON Schema with types, enums, formats and per-field descriptions. Use **strict** mode (`strict: true`, `additionalProperties: false`) so arguments always validate.
- **Output** — concise, structured, only the fields the model needs. Include IDs the model may pass to the next tool.

### Tool-set design
- Fewer, well-scoped tools beat dozens of overlapping ones; overlapping tools cause wrong-tool selection.
- Prefer **workflow-shaped tools** (`schedule_meeting(attendees, window)`) over raw CRUD that forces the model to orchestrate ten calls.
- Separate **read** tools from **write** tools; require confirmation for destructive ones.
- With very large tool catalogues, load tools dynamically (tool search) instead of sending all definitions every request.

### Parallel tool calls
Models can emit several independent calls in one turn ("get weather in Paris *and* Tokyo"). Execute them concurrently, then return **all results in a single user message**. Splitting results across separate messages breaks the pairing and discourages future parallel calls.

### Error recovery
Tools fail: timeouts, 404s, invalid arguments. **Never drop a failed call** — return a `tool_result` flagged as an error with an *actionable* message ("order_id must look like ORD-12345; got '12345'"). The model will usually correct itself. Also: validate inputs before executing, set timeouts per tool, cap total iterations, and detect loops (same call with same args repeated).

### Controlling tool use
`tool_choice` can let the model decide (`auto`), forbid tools (`none`), or — on some models — force a call. Check model support: several 2026 models reject forced tool choice and expect `auto` plus clear instructions or structured outputs instead.
''',
  flow: FlowDiagram(
    title: 'The tool-calling loop',
    diagram: r'''
 messages + tool schemas
        │
        ▼
 ┌──────────────┐ stop_reason
 │     LLM      ├── end_turn ──► answer
 └──────┬───────┘
        │ tool_use × N (ids)
        ▼
 validate args ── bad ─┐
        │ ok           │
        ▼              │
 execute in parallel   │
 (timeout per tool)    │
        │              │
        ▼              ▼
 tool_result × N (same ids,
 is_error on failures) in ONE
 user message ───► back to LLM
 (max_iterations guard)''',
  ),
  code: [
    CodeSample(
      title: 'Manual tool loop with parallel execution and error results',
      language: 'python',
      filename: 'tool_loop.py',
      code: r'''
import json
from concurrent.futures import ThreadPoolExecutor
import anthropic

client = anthropic.Anthropic()

TOOLS = [{
    "name": "get_order_status",
    "description": ("Look up an order's shipping status by order id. Use when the "
                    "customer asks where an order is. Read-only. Returns status, "
                    "carrier and ETA."),
    "strict": True,
    "input_schema": {
        "type": "object",
        "properties": {"order_id": {"type": "string",
                                    "description": "Format ORD-12345"}},
        "required": ["order_id"],
        "additionalProperties": False,
    },
}]

def get_order_status(order_id: str) -> dict:
    if not order_id.startswith("ORD-"):
        raise ValueError(f"order_id must look like ORD-12345, got {order_id!r}")
    return {"order_id": order_id, "status": "in_transit", "carrier": "DHL",
            "eta": "2026-12-02"}

REGISTRY = {"get_order_status": get_order_status}

def execute(block) -> dict:
    try:
        out = REGISTRY[block.name](**block.input)
        return {"type": "tool_result", "tool_use_id": block.id,
                "content": json.dumps(out)}
    except Exception as exc:                       # never drop a failed call
        return {"type": "tool_result", "tool_use_id": block.id,
                "content": f"Error: {exc}", "is_error": True}

def run(user_text: str, max_iterations: int = 8) -> str:
    messages = [{"role": "user", "content": user_text}]
    for _ in range(max_iterations):
        resp = client.messages.create(model="claude-opus-5-5", max_tokens=16000,
                                      tools=TOOLS, messages=messages)
        messages.append({"role": "assistant", "content": resp.content})
        if resp.stop_reason != "tool_use":
            return "".join(b.text for b in resp.content if b.type == "text")
        calls = [b for b in resp.content if b.type == "tool_use"]
        with ThreadPoolExecutor() as pool:         # independent calls run together
            results = list(pool.map(execute, calls))
        messages.append({"role": "user", "content": results})   # ONE message
    raise RuntimeError("max iterations reached — possible tool loop")
''',
      note: 'The SDK tool runner (client.beta.messages.tool_runner) automates this loop once you understand it.',
    ),
  ],
  pitfalls: [
    'One-line tool descriptions, leaving the model guessing when to call which tool.',
    'Silently dropping failed tool calls instead of returning an error tool_result.',
    'Returning parallel tool results in separate messages.',
    'Huge raw API payloads as tool output, flooding the context window.',
    'No iteration cap, so a confused agent loops on the same call until the budget is gone.',
  ],
  takeaways: [
    'The model proposes calls; your code validates, executes and returns results by id.',
    'Descriptions and strict schemas are the main levers for correct tool use.',
    'Design few, workflow-shaped, read/write-separated tools with concise outputs.',
    'Run parallel calls concurrently and return all results in one message.',
    'Return actionable errors, set timeouts, cap iterations and detect loops.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'A tool call fails with a timeout. What should your loop send back?',
      options: [
        'Nothing; retry silently next turn',
        'A tool_result with the same tool_use_id, marked as an error with an actionable message',
        'A new user message saying "try again"',
        'Restart the whole conversation',
      ],
      answer: 1,
      explanation: 'Every tool_use needs a matching tool_result. Flagging the error lets the model adapt (retry, use another tool, or explain).',
    ),
    QuizQuestion(
      prompt: 'The model requests three independent tool calls in one turn. Best handling?',
      options: [
        'Run them sequentially and send three separate user messages',
        'Run them concurrently and return all three tool_results in one user message',
        'Only run the first one',
        'Ask the model to choose one',
      ],
      answer: 1,
      explanation: 'Parallel execution cuts latency, and a single message keeps the call/result pairing intact.',
    ),
    QuizQuestion(
      prompt: 'Your agent often calls `search_docs` when it should call `search_tickets`. First fix to try?',
      options: [
        'Raise temperature',
        'Rewrite both descriptions to say clearly what each searches and when to use or avoid it',
        'Remove the system prompt',
        'Add more tools',
      ],
      answer: 1,
      explanation: 'Tool selection is driven mainly by names and descriptions; disambiguating them is the cheapest, most effective fix.',
    ),
  ],
);

// ---------------------------------------------------------------------------
const _l2 = Lesson(
  id: 'm5-l2',
  title: 'Model Context Protocol (MCP) Deep Dive',
  summary: 'Host-client-server architecture, tools/resources/prompts, sampling and elicitation, stdio vs Streamable HTTP.',
  minutes: 24,
  xp: 70,
  concept: r'''
## USB-C for AI applications

Before MCP, every AI app wrote bespoke integrations for every tool (M apps × N tools). The **Model Context Protocol**, introduced by Anthropic in late 2024 and now an open standard supported across Claude, ChatGPT, Gemini, VS Code, Cursor and most agent frameworks, defines one protocol so any compliant client can use any compliant server (M + N).

### Architecture
- **Host** — the AI application the user interacts with (Claude Desktop, Claude Code, Cursor, your agent app). It manages security, consent and the LLM.
- **Client** — a connector inside the host; each client holds a **1:1 session with one server**.
- **Server** — a program exposing capabilities (GitHub, Postgres, Notion, your internal API).

Messages are **JSON-RPC 2.0**. A session starts with an `initialize` handshake in which client and server agree on a **protocol version** and exchange **capabilities**, followed by an `initialized` notification.

### Server primitives (who controls them)
| Primitive | Controlled by | Purpose |
|---|---|---|
| **Tools** | the model | Actions/functions the model can call (`tools/list`, `tools/call`). Tools may declare an `outputSchema` and return `structuredContent`. |
| **Resources** | the application | Read-only context addressed by URI (`file://`, `postgres://schema/orders`) the host can attach; clients can subscribe to changes. |
| **Prompts** | the user | Reusable templates, often surfaced as slash commands. |

### Client primitives (server → client requests)
- **Sampling** — the server asks the host's LLM to generate text, so servers can use AI without their own API key (the host keeps control and consent).
- **Roots** — the client tells the server which filesystem/URI boundaries it may operate in.
- **Elicitation** — the server asks the user for structured input mid-task ("Which repository?").

Servers can also send notifications such as `notifications/tools/list_changed`, logging and progress updates.

### Transports
- **stdio** — the host launches the server as a local subprocess and exchanges newline-delimited JSON-RPC over stdin/stdout. Simple, fast, local-only. **Never write logs to stdout** — it corrupts the protocol stream; log to stderr.
- **Streamable HTTP** — the server exposes one HTTP endpoint; clients `POST` JSON-RPC messages and the server responds with JSON or an SSE stream for long-running/streaming responses, with an `Mcp-Session-Id` header for sessions. It replaced the older HTTP+SSE transport and is how **remote** servers are deployed.

### Authorization
Remote servers use **OAuth 2.1**: the MCP server acts as an OAuth *resource server*, advertises its authorization server via protected-resource metadata, and validates access tokens issued *for it*. A server must **not** pass the client's token through to upstream APIs (the confused-deputy problem) — it obtains its own upstream credentials.

### Security reality
MCP servers run code and see data. Threats include **tool poisoning** (malicious instructions hidden in tool descriptions), **rug pulls** (a server changing tool definitions after approval), prompt injection via tool results, and over-privileged credentials. Install servers from trusted sources, pin versions, review tool descriptions, and require user confirmation for sensitive tools.
''',
  flow: FlowDiagram(
    title: 'MCP architecture',
    diagram: r'''
 ┌──────────── HOST (e.g. Claude) ─────────┐
 │   LLM ◄──► orchestration + consent      │
 │   ┌────────┐ ┌────────┐ ┌────────┐      │
 │   │client A│ │client B│ │client C│      │
 └───┴───┬────┴─┴───┬────┴─┴───┬────┴──────┘
     stdio│   Streamable│HTTP   │stdio
         ▼           ▼  (OAuth) ▼
   ┌─────────┐ ┌──────────┐ ┌──────────┐
   │Postgres │ │ GitHub   │ │ local FS │
   │ server  │ │ (remote) │ │ server   │
   └─────────┘ └──────────┘ └──────────┘
 server → tools · resources · prompts
 client → sampling · roots · elicitation''',
  ),
  code: [
    CodeSample(
      title: 'What actually goes over the wire (JSON-RPC 2.0)',
      language: 'json',
      code: r'''
// client → server
{"jsonrpc": "2.0", "id": 1, "method": "initialize",
 "params": {"protocolVersion": "2025-11-25",
            "capabilities": {"elicitation": {}},
            "clientInfo": {"name": "my-agent", "version": "1.4.0"}}}

// server → client
{"jsonrpc": "2.0", "id": 1,
 "result": {"protocolVersion": "2025-11-25",
            "capabilities": {"tools": {"listChanged": true}, "resources": {}},
            "serverInfo": {"name": "orders-db", "version": "0.3.0"}}}

// client → server (notification: no id, no response)
{"jsonrpc": "2.0", "method": "notifications/initialized"}

// client → server
{"jsonrpc": "2.0", "id": 2, "method": "tools/call",
 "params": {"name": "get_order", "arguments": {"order_id": "ORD-1042"}}}

// server → client
{"jsonrpc": "2.0", "id": 2,
 "result": {"content": [{"type": "text",
                         "text": "{\"status\": \"shipped\", \"eta\": \"2026-12-02\"}"}],
            "isError": false}}
''',
      note: 'Comments are for reading only — real JSON-RPC messages contain no comments.',
    ),
    CodeSample(
      title: 'Registering servers in a host',
      language: 'json',
      filename: 'claude_desktop_config.json',
      code: r'''
{
  "mcpServers": {
    "orders-db": {
      "command": "uv",
      "args": ["run", "--directory", "/opt/mcp/orders", "server.py"],
      "env": { "DATABASE_URL": "postgresql://mcp_readonly@db:5432/shop" }
    },
    "github": {
      "type": "http",
      "url": "https://api.githubcopilot.com/mcp/"
    }
  }
}
''',
      note: 'Local stdio servers are launched as subprocesses; remote HTTP servers authenticate with OAuth. Exact config keys vary slightly by host.',
    ),
  ],
  pitfalls: [
    'Printing debug logs to stdout in a stdio server, corrupting the JSON-RPC stream.',
    'Building new remote servers on the deprecated HTTP+SSE transport instead of Streamable HTTP.',
    'Passing the user\'s access token straight through to upstream APIs (confused deputy).',
    'Installing community MCP servers without reading their tool descriptions or pinning versions.',
    'Exposing everything as tools when read-only context fits better as resources.',
  ],
  takeaways: [
    'MCP turns M×N bespoke integrations into M+N standard ones.',
    'Host contains clients; each client has a 1:1 JSON-RPC session with a server.',
    'Server primitives: tools (model), resources (app), prompts (user); client primitives: sampling, roots, elicitation.',
    'stdio for local subprocesses; Streamable HTTP with OAuth 2.1 for remote servers.',
    'Treat servers as code with access to your data: trust, pin, review and confirm.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'Which MCP primitive should expose a database schema the host attaches as read-only context?',
      options: ['Tool', 'Resource', 'Prompt', 'Sampling'],
      answer: 1,
      explanation: 'Resources are application-controlled, URI-addressed context. Tools are for model-invoked actions.',
    ),
    QuizQuestion(
      prompt: 'Your stdio MCP server randomly fails to connect after you added `print("debug")`. Why?',
      options: [
        'print is too slow',
        'stdout carries the JSON-RPC stream; stray output corrupts it — log to stderr',
        'stdio servers cannot use Python',
        'The protocol version changed',
      ],
      answer: 1,
      explanation: 'In stdio transport, stdout is reserved for protocol messages.',
    ),
    QuizQuestion(
      prompt: 'What does the MCP "sampling" capability let a server do?',
      options: [
        'Sample rows from a database',
        'Ask the host\'s LLM to generate a completion, under the host\'s control',
        'Randomly choose a tool',
        'Stream logs',
      ],
      answer: 1,
      explanation: 'Sampling lets servers request model generations through the client, without holding their own model credentials.',
    ),
  ],
);

// ---------------------------------------------------------------------------
const _l3 = Lesson(
  id: 'm5-l3',
  title: 'Building Custom MCP Servers (FastMCP & TypeScript)',
  summary: 'Decorator-based servers in Python, the TypeScript SDK, testing with the Inspector and securing credentials.',
  minutes: 26,
  xp: 80,
  concept: r'''
## From function to MCP tool in minutes

### Python: FastMCP
The official Python SDK (`mcp` package) ships **FastMCP**, a decorator API; the standalone `fastmcp` project extends the same ideas with extra features (auth providers, proxying, composition). Type hints and docstrings become the JSON Schema and description automatically.
- `@mcp.tool()` — a callable action. Return dicts/Pydantic models for structured output.
- `@mcp.resource("orders://{order_id}")` — URI-templated read-only context.
- `@mcp.prompt()` — a reusable prompt template.
- A `Context` parameter gives logging (`await ctx.info(...)`), progress reporting and access to elicitation/sampling.
- Run with `mcp.run()` (stdio by default) or `mcp.run(transport="streamable-http")` for remote deployment.

### TypeScript: the official SDK
`@modelcontextprotocol/sdk` provides `McpServer`; register tools with a **Zod** input schema and connect a transport (`StdioServerTransport` or the Streamable HTTP transport inside an Express/Hono app).

### Test before you connect
- **MCP Inspector** (`npx @modelcontextprotocol/inspector`) — a UI to list tools, call them with arguments, read resources and watch raw messages.
- Unit-test tool functions directly; they're plain functions.
- Then add the server to a host (Claude Desktop/Code, Cursor) and test real prompts: does the model pick the right tool from your descriptions?

### Securing an MCP server
1. **Credentials stay server-side** — read from environment variables or a secret manager at startup. Never accept API keys as tool arguments, never return them in results, never log them.
2. **Least privilege** — a read-only database role, fine-grained GitHub tokens scoped to specific repos, Notion integrations shared only with needed pages.
3. **Validate every input** — enums, regexes, max lengths, numeric bounds. Use **parameterised SQL**; never interpolate model-generated strings into queries. If you offer free-form SQL, enforce read-only transactions, statement timeouts and row limits.
4. **Bound outputs** — cap rows/characters so one call can't flood the context.
5. **Separate read and write tools**; mark destructive tools clearly so hosts can require confirmation (tool annotations like `readOnlyHint` / `destructiveHint` help hosts decide).
6. **Remote servers** — OAuth 2.1, validate token audience, per-user upstream tokens, rate limiting and audit logs of every call (who, what, arguments, result size).
7. **Treat upstream data as untrusted** — content you return (issue bodies, emails, web pages) may contain prompt injections; delimit it and never let it trigger privileged actions without confirmation.
''',
  flow: FlowDiagram(
    title: 'Secure FastMCP server layout',
    diagram: r'''
 host (Claude / Cursor)
        │ stdio  or  HTTPS + OAuth
        ▼
 ┌───────────────────────────────┐
 │ FastMCP("orders")             │
 │  @tool get_order(order_id)    │──┐
 │  @tool search_orders(email,   │  │ validate
 │        limit ≤ 20)            │  │ (regex,
 │  @resource orders://schema    │  │ bounds)
 │  @prompt refund_review(...)   │  │
 └──────────────┬────────────────┘◄─┘
                │ env: DATABASE_URL
                ▼ (read-only role,
 Postgres ◄─ parameterised SQL,
             statement_timeout)''',
  ),
  code: [
    CodeSample(
      title: 'Python FastMCP server: tools, resource and prompt over Postgres',
      language: 'python',
      filename: 'server.py',
      code: r'''
import os
import re
import asyncpg
from mcp.server.fastmcp import Context, FastMCP

mcp = FastMCP("orders")
ORDER_ID = re.compile(r"^ORD-\d{4,8}$")
_pool: asyncpg.Pool | None = None

async def pool() -> asyncpg.Pool:
    global _pool
    if _pool is None:  # DATABASE_URL uses a READ-ONLY role
        _pool = await asyncpg.create_pool(
            os.environ["DATABASE_URL"],
            server_settings={"statement_timeout": "3000",
                             "default_transaction_read_only": "on"})
    return _pool

@mcp.tool()
async def get_order(order_id: str, ctx: Context) -> dict:
    """Get one order's status, total and items. Use when the user gives an
    order id like ORD-10423. Read-only."""
    if not ORDER_ID.match(order_id):
        raise ValueError("order_id must match ORD-<4-8 digits>")
    await ctx.info(f"looking up {order_id}")       # goes to the host log, not stdout
    row = await (await pool()).fetchrow(
        "SELECT id, status, total_cents, created_at FROM orders WHERE id = $1",
        order_id)                                  # parameterised
    if row is None:
        raise ValueError(f"no order {order_id}")
    return {"id": row["id"], "status": row["status"],
            "total": row["total_cents"] / 100, "created": row["created_at"].isoformat()}

@mcp.tool()
async def search_orders(customer_email: str, limit: int = 10) -> list[dict]:
    """List a customer's most recent orders by email (max 20)."""
    limit = max(1, min(limit, 20))                 # bound the output
    rows = await (await pool()).fetch(
        "SELECT id, status FROM orders WHERE customer_email = $1 "
        "ORDER BY created_at DESC LIMIT $2", customer_email.lower(), limit)
    return [dict(r) for r in rows]

@mcp.resource("orders://schema")
def orders_schema() -> str:
    """Column reference for the orders table."""
    return "orders(id text, status text, total_cents int, customer_email text, created_at timestamptz)"

@mcp.prompt()
def refund_review(order_id: str) -> str:
    return (f"Review order {order_id} for refund eligibility under the 30-day policy. "
            "Use get_order first, then summarise eligibility and next steps.")

if __name__ == "__main__":
    mcp.run()          # stdio; use mcp.run(transport="streamable-http") to serve remotely
''',
    ),
    CodeSample(
      title: 'TypeScript MCP server with a Zod-validated tool',
      language: 'typescript',
      filename: 'src/index.ts',
      code: r'''
import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";
import { z } from "zod";

const token = process.env.GITHUB_TOKEN;   // fine-grained, read-only, specific repos
if (!token) throw new Error("GITHUB_TOKEN is required");

const server = new McpServer({ name: "github-issues", version: "1.0.0" });

server.registerTool(
  "list_open_issues",
  {
    title: "List open issues",
    description: "List open issues for an owner/repo, newest first. Read-only.",
    inputSchema: {
      repo: z.string().regex(/^[\w.-]+\/[\w.-]+$/).describe("owner/repo"),
      limit: z.number().int().min(1).max(30).default(10),
    },
  },
  async ({ repo, limit }) => {
    const res = await fetch(
      `https://api.github.com/repos/${repo}/issues?state=open&per_page=${limit}`,
      { headers: { Authorization: `Bearer ${token}`, Accept: "application/vnd.github+json" } },
    );
    if (!res.ok) {
      return { isError: true, content: [{ type: "text", text: `GitHub ${res.status}` }] };
    }
    const issues = (await res.json()) as Array<{ number: number; title: string }>;
    const lines = issues.map((i) => `#${i.number} ${i.title}`).join("\n");
    return { content: [{ type: "text", text: lines || "No open issues." }] };
  },
);

await server.connect(new StdioServerTransport());
console.error("github-issues MCP server running on stdio");   // stderr, not stdout
''',
    ),
    CodeSample(
      title: 'Test with the MCP Inspector',
      language: 'bash',
      code: r'''
# Python server
npx @modelcontextprotocol/inspector uv run server.py

# TypeScript server (after building)
npx @modelcontextprotocol/inspector node build/index.js
''',
    ),
  ],
  pitfalls: [
    'Accepting API keys or database URLs as tool arguments.',
    'Building SQL by string interpolation from model-generated input.',
    'Using an admin database role or an all-repos GitHub token for a read-only use case.',
    'Unbounded tool output (SELECT * with no LIMIT) that blows up the host\'s context.',
    'Skipping the Inspector and debugging schema problems through the chat UI.',
  ],
  takeaways: [
    'FastMCP turns typed, documented Python functions into MCP tools, resources and prompts.',
    'The TypeScript SDK uses McpServer + Zod schemas + a transport.',
    'Test with the MCP Inspector, then with real prompts in a host.',
    'Secrets live server-side; scopes are least-privilege; inputs are validated; SQL is parameterised.',
    'Bound outputs, separate read/write tools and audit remote calls.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'Where should your MCP server get its Notion API token?',
      options: [
        'As a required argument on every tool',
        'From an environment variable or secret manager on the server side',
        'Hard-coded in the tool description',
        'From the model\'s system prompt',
      ],
      answer: 1,
      explanation: 'Credentials must never pass through the model; load them server-side at startup.',
    ),
    QuizQuestion(
      prompt: 'Which practice prevents SQL injection from model-generated arguments?',
      options: [
        'Asking the model to escape quotes',
        'Parameterised queries plus input validation and a read-only role',
        'Using f-strings carefully',
        'Lowering temperature',
      ],
      answer: 1,
      explanation: 'Parameterisation separates data from code; validation and least privilege limit blast radius.',
    ),
    QuizQuestion(
      prompt: 'How do you expose a FastMCP server to remote clients instead of a local subprocess?',
      options: [
        'mcp.run(transport="streamable-http") behind HTTPS with OAuth',
        'mcp.run() with a public IP',
        'Copy the server to every client machine',
        'Use the deprecated SSE transport',
      ],
      answer: 0,
      explanation: 'Streamable HTTP is the standard remote transport; secure it with TLS and OAuth 2.1.',
    ),
  ],
);
