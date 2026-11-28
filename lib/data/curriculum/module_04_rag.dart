import 'models.dart';

const module04 = CurriculumModule(
  number: 4,
  id: 'm4',
  title: 'RAG & Memory Systems',
  tagline: 'Ground models in your data with retrieval that actually finds the right chunk.',
  summary:
      'Embeddings and vector databases, hybrid lexical + semantic search, chunking strategies and '
      'reranking, agentic RAG loops with citation verification, and the memory architecture that '
      'lets agents remember users across sessions.',
  axis: SkillAxis.rag,
  level: Level.intermediate,
  outcomes: [
    'Choose an embedding model and vector store, and implement hybrid search with RRF.',
    'Pick chunking strategies per document type and add a cross-encoder reranker.',
    'Build an agentic RAG loop that rewrites queries, grades evidence and verifies citations.',
    'Design short-term and long-term agent memory with privacy controls.',
  ],
  lessons: [_l1, _l2, _l3, _l4],
);

// ---------------------------------------------------------------------------
const _l1 = Lesson(
  id: 'm4-l1',
  title: 'Embeddings, Vector Databases & Hybrid Search',
  summary: 'Dense vectors, ANN indexes, choosing Pinecone/Qdrant/pgvector/Chroma, and BM25 + dense fusion.',
  minutes: 22,
  xp: 60,
  concept: r'''
## Why RAG

Models don't know your private, recent or long-tail data, and fine-tuning is a poor way to teach facts. **Retrieval-Augmented Generation** fetches relevant passages at query time and puts them in context, so answers are current, citable and scoped to what the user may see.

### Embeddings
An embedding model maps text to a dense vector (e.g. 768–3072 dimensions) where semantically similar texts are close. Similarity is usually **cosine** (or dot product on normalised vectors).
- Options: hosted (OpenAI `text-embedding-3-*`, Cohere Embed, Voyage, Gemini embeddings) or open (BGE, E5, Nomic, Qwen3-Embedding) you can self-host.
- Pick by **retrieval quality on your data** (benchmark with a small labelled set), language coverage, max input length, dimension (storage cost) and price. Some models support shortened ("Matryoshka") vectors to trade accuracy for storage.
- **Never mix embedding models** in one index; changing models means re-embedding everything.
- Asymmetric models use different prefixes/modes for *queries* vs *documents* — follow the model card.

### Vector indexes
Exact search is O(n). Production uses **approximate nearest neighbour (ANN)** indexes, most commonly **HNSW** (a layered proximity graph): tune `M` / `ef_construction` at build time and `ef_search` at query time to trade recall for latency. Always combine with **metadata filters** (tenant, ACL, doc type, date) — filtering is how you enforce permissions in RAG.

### Choosing a store
| Store | Sweet spot |
|---|---|
| **pgvector** | You already run Postgres: SQL joins, transactions, row-level security, one less system. HNSW and IVFFlat indexes. |
| **Qdrant** | Open-source, fast, rich payload filtering, native sparse vectors for hybrid search, self-host or cloud. |
| **Pinecone** | Fully managed serverless; minimal ops, namespaces per tenant, integrated hybrid and reranking options. |
| **Chroma** | Embedded/local prototyping and small apps; simplest developer experience. |

### Hybrid search
Dense vectors capture meaning but miss exact tokens — product codes (`SKU-88A2`), error strings, names, acronyms. **BM25** (lexical, sparse) nails exact terms but misses paraphrases. Run both and fuse them with **Reciprocal Rank Fusion**:

`RRF(d) = Σ 1 / (k + rank_i(d))`, with `k ≈ 60`.

RRF uses ranks, not raw scores, so it needs no score normalisation across very different retrievers. Hybrid search is the single most reliable upgrade over naive dense-only RAG.
''',
  flow: FlowDiagram(
    title: 'Hybrid retrieval with RRF',
    diagram: r'''
            user query
          ┌─────┴──────┐
          ▼            ▼
   embed(query)    BM25 / FTS
          │            │
   HNSW top-40    lexical top-40
   + tenant filter + tenant filter
          │            │
          └─────┬──────┘
                ▼
   RRF: Σ 1/(60 + rank)
                │
                ▼
     fused top-k (→ reranker)''',
  ),
  code: [
    CodeSample(
      title: 'pgvector: schema, indexes and hybrid search with RRF in SQL',
      language: 'sql',
      filename: 'hybrid.sql',
      code: r'''
CREATE EXTENSION IF NOT EXISTS vector;

CREATE TABLE chunks (
  id         bigserial PRIMARY KEY,
  tenant_id  text   NOT NULL,
  doc_id     text   NOT NULL,
  section    text,
  content    text   NOT NULL,
  embedding  vector(1536) NOT NULL,
  tsv        tsvector GENERATED ALWAYS AS (to_tsvector('english', content)) STORED
);
CREATE INDEX chunks_hnsw ON chunks USING hnsw (embedding vector_cosine_ops);
CREATE INDEX chunks_fts  ON chunks USING gin (tsv);
CREATE INDEX chunks_tenant ON chunks (tenant_id);

-- $1 = query embedding, $2 = query text, $3 = tenant id
WITH dense AS (
  SELECT id, row_number() OVER (ORDER BY embedding <=> $1) AS r
  FROM chunks
  WHERE tenant_id = $3
  ORDER BY embedding <=> $1
  LIMIT 40
),
lexical AS (
  SELECT c.id, row_number() OVER (ORDER BY ts_rank_cd(c.tsv, q) DESC) AS r
  FROM chunks c, websearch_to_tsquery('english', $2) q
  WHERE c.tenant_id = $3 AND c.tsv @@ q
  ORDER BY ts_rank_cd(c.tsv, q) DESC
  LIMIT 40
)
SELECT c.id, c.doc_id, c.section, c.content,
       COALESCE(1.0 / (60 + d.r), 0) + COALESCE(1.0 / (60 + l.r), 0) AS rrf
FROM chunks c
LEFT JOIN dense   d ON d.id = c.id
LEFT JOIN lexical l ON l.id = c.id
WHERE d.id IS NOT NULL OR l.id IS NOT NULL
ORDER BY rrf DESC
LIMIT 10;
''',
      note: 'Postgres full-text ranking is BM25-like, not true BM25; for exact BM25 use an extension such as ParadeDB pg_search, Qdrant sparse vectors or OpenSearch.',
    ),
  ],
  pitfalls: [
    'Dense-only retrieval that misses exact identifiers like SKUs, error codes and names.',
    'Re-embedding part of an index with a new model, so query and document vectors live in different spaces.',
    'Enforcing permissions in the prompt instead of with metadata filters in the query.',
    'Choosing an embedding model from a leaderboard without testing recall on your own queries.',
    'Spinning up a separate vector database when Postgres + pgvector would have been enough.',
  ],
  takeaways: [
    'RAG grounds answers in current, private, citable data at query time.',
    'Embedding quality on your data matters more than vector DB brand.',
    'HNSW ANN + metadata filters = fast, permission-aware retrieval.',
    'Hybrid (BM25 + dense) with RRF beats either retriever alone.',
    'pgvector is a strong default when you already run Postgres.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'Users search for "error E-4471" and dense retrieval returns generic troubleshooting pages. Best fix?',
      options: [
        'Use a larger embedding dimension',
        'Add lexical BM25 search and fuse results with RRF',
        'Lower the temperature',
        'Increase chunk overlap',
      ],
      answer: 1,
      explanation: 'Exact tokens like error codes are a lexical-match problem; hybrid search recovers them.',
    ),
    QuizQuestion(
      prompt: 'Why does RRF fuse ranks rather than raw similarity scores?',
      options: [
        'Ranks are cheaper to store',
        'Scores from BM25 and cosine similarity are on incomparable scales; ranks need no normalisation',
        'Raw scores are always identical',
        'RRF is required by pgvector',
      ],
      answer: 1,
      explanation: 'BM25 scores are unbounded while cosine is in [-1, 1]. Rank-based fusion sidesteps calibration.',
    ),
    QuizQuestion(
      prompt: 'A multi-tenant SaaS RAG must never show tenant A\'s documents to tenant B. Where is this enforced?',
      options: [
        'In the system prompt: "only use your tenant\'s documents"',
        'As a metadata filter (or RLS) in the retrieval query',
        'By using a different temperature per tenant',
        'By the reranker',
      ],
      answer: 1,
      explanation: 'Access control must happen before documents reach the model, via filters or row-level security.',
    ),
  ],
);

// ---------------------------------------------------------------------------
const _l2 = Lesson(
  id: 'm4-l2',
  title: 'Chunking Strategies & Reranking',
  summary: 'Fixed, recursive, semantic and document-aware chunking, parent-child retrieval and cross-encoder reranking.',
  minutes: 20,
  xp: 60,
  concept: r'''
## Retrieval quality is decided at ingestion

You can only retrieve what you indexed well. Chunking is the most under-rated RAG decision.

### The trade-off
- **Too small** (e.g. 100 tokens): precise matches but fragments lose context ("it" with no antecedent, a table row without its header).
- **Too large** (e.g. 2,000 tokens): context is complete but the embedding blurs many topics, retrieval precision drops and you waste context window.
- Typical starting point: **300–800 tokens with 10–20% overlap**, then tune with an eval.

### Strategies
1. **Fixed-size** — split every N tokens with overlap. Simple baseline; ignores structure.
2. **Recursive** — try separators in order (`\n\n` → `\n` → `. ` → ` `) to stay under the size limit while preserving paragraphs and sentences. The best general default.
3. **Semantic** — embed sentences and split where similarity between neighbours drops, so each chunk is about one topic. Better coherence; costs embedding calls at ingestion.
4. **Document-aware** — respect the format: Markdown/HTML headings, PDF layout (use a parser such as Unstructured or Docling), code by function/class, **tables kept whole** with their headers, FAQs as Q+A pairs, emails per message.

### Retrieval-time tricks
- **Contextual chunk headers** — prepend `Doc title > Section > Subsection` to every chunk before embedding. Cheap and effective.
- **Contextual retrieval** — have an LLM write a 1–2 sentence context for each chunk ("This section of the 2025 Expense Policy covers international travel per diems") and embed that with the chunk. Costly at ingestion (use prompt caching over the full document), large recall gains.
- **Parent-child (small-to-big)** — embed small child chunks for precise matching, but return the larger parent section to the model.
- Store rich **metadata** (source, section, page, date, ACL) for filtering and citations.

### Reranking
Bi-encoder retrieval (embeddings) is fast because query and document are encoded separately — but that limits accuracy. A **cross-encoder reranker** reads the query and each candidate *together* and scores relevance much more precisely.

Pattern: **retrieve top 30–100 cheaply (hybrid) → rerank → keep top 3–8**. Options: Cohere Rerank, Voyage rerankers, Jina, or open models like `bge-reranker-v2-m3`. Reranking typically adds 50–300 ms and is one of the highest-ROI RAG upgrades.

### Measure it
Track **recall@k** (is the right chunk in the top k?) and **MRR** on a labelled query set *before* looking at generated answers. If the right chunk isn't retrieved, no prompt can save the answer.
''',
  flow: FlowDiagram(
    title: 'Ingest → retrieve → rerank',
    diagram: r'''
 INGEST
 PDF/MD/HTML ─► layout-aware parse
        │
        ▼
 recursive / header split (500t, 15%)
        │ + "Doc > Section" header
        ▼
 embed child chunks ─► vector + BM25
 (parent sections stored separately)

 QUERY
 query ─► hybrid top-50
        │
        ▼
 cross-encoder rerank ─► top-5
        │ swap child → parent
        ▼
 context for the LLM (with cites)''',
  ),
  code: [
    CodeSample(
      title: 'Header-aware chunking + local cross-encoder reranking',
      language: 'python',
      filename: 'chunk_rerank.py',
      code: r'''
from langchain_text_splitters import (
    MarkdownHeaderTextSplitter, RecursiveCharacterTextSplitter)
from sentence_transformers import CrossEncoder

def chunk_markdown(doc_title: str, markdown: str) -> list[dict]:
    by_header = MarkdownHeaderTextSplitter(
        headers_to_split_on=[("#", "h1"), ("##", "h2"), ("###", "h3")])
    sizer = RecursiveCharacterTextSplitter.from_tiktoken_encoder(
        encoding_name="cl100k_base", chunk_size=500, chunk_overlap=75)
    chunks = []
    for section in by_header.split_text(markdown):
        path = " > ".join(section.metadata.get(h, "") for h in ("h1", "h2", "h3")
                          if section.metadata.get(h))
        for piece in sizer.split_text(section.page_content):
            chunks.append({
                # contextual header goes INTO the embedded text
                "text": f"{doc_title} > {path}\n\n{piece}",
                "section": path,
            })
    return chunks

reranker = CrossEncoder("BAAI/bge-reranker-v2-m3")

def rerank(query: str, candidates: list[dict], top_n: int = 5) -> list[dict]:
    scores = reranker.predict([(query, c["text"]) for c in candidates])
    ranked = sorted(zip(candidates, scores), key=lambda x: x[1], reverse=True)
    return [c | {"rerank_score": float(s)} for c, s in ranked[:top_n]]
''',
    ),
  ],
  pitfalls: [
    'One fixed chunk size for every document type, splitting tables and code mid-structure.',
    'Chunks with no title/section context, so "the policy above" or "it" is meaningless after retrieval.',
    'Judging chunking by eyeballing answers instead of measuring recall@k on labelled queries.',
    'Sending top-30 raw retrieval results to the LLM instead of reranking down to the best few.',
    'Parsing PDFs as flat text and losing headings, columns and table structure.',
  ],
  takeaways: [
    'Start with recursive or header-aware chunks of ~300–800 tokens and 10–20% overlap.',
    'Match chunking to document structure; keep tables and code units intact.',
    'Contextual headers and parent-child retrieval add context cheaply.',
    'Retrieve wide, rerank with a cross-encoder, keep a handful.',
    'Measure retrieval (recall@k, MRR) separately from generation.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'Why is a cross-encoder reranker more accurate than embedding similarity?',
      options: [
        'It uses bigger vectors',
        'It scores query and document jointly, attending across both texts',
        'It ignores the query',
        'It caches results',
      ],
      answer: 1,
      explanation: 'Bi-encoders embed texts separately; cross-encoders process the pair together for a far richer relevance judgment.',
    ),
    QuizQuestion(
      prompt: 'Retrieved chunks often say "as described in the table above" with no table. Best fix?',
      options: [
        'Increase temperature',
        'Use document-aware chunking that keeps tables whole and/or parent-child retrieval',
        'Reduce top-k to 1',
        'Switch vector database',
      ],
      answer: 1,
      explanation: 'Structure-aware splitting and returning the parent section restore the context the fragment depends on.',
    ),
    QuizQuestion(
      prompt: 'Answers are wrong. You check and the correct chunk is not in the top-20 retrieved. What should you tune first?',
      options: [
        'The generation prompt',
        'Retrieval: chunking, hybrid search, embeddings or query rewriting',
        'Answer length',
        'Streaming settings',
      ],
      answer: 1,
      explanation: 'If the evidence isn\'t retrieved, generation can\'t fix it. Debug retrieval recall first.',
    ),
  ],
);

// ---------------------------------------------------------------------------
const _l3 = Lesson(
  id: 'm4-l3',
  title: 'Agentic RAG: Rewriting, Reflection & Citation Grounding',
  summary: 'Let the system decide what to retrieve, check its evidence, cite sources and abstain when unsure.',
  minutes: 22,
  xp: 70,
  concept: r'''
## From one-shot retrieval to a retrieval loop

Naive RAG embeds the raw question once, stuffs the top-k into a prompt and hopes. It fails on vague questions, multi-part questions, questions needing several sources, and questions the corpus can't answer. **Agentic RAG** adds decisions and checks around retrieval.

### Before retrieval: understand the query
- **Query rewriting** — turn conversational input ("what about for contractors?") into a standalone query using chat history.
- **Multi-query** — generate 3–5 paraphrases, retrieve for each, fuse results (RRF).
- **Decomposition** — split "Compare our EU and US parental leave" into sub-questions answered separately.
- **HyDE** — generate a hypothetical answer and embed *that*; it often lands closer to real answer passages than a short question does.
- **Routing** — decide *whether* retrieval is needed, and *which* source (policy index, product docs, SQL database, web).

### After retrieval: grade the evidence
- **Relevance grading** — a fast model labels each chunk relevant / irrelevant; drop the noise.
- **Corrective RAG** — if too little relevant evidence survives, rewrite the query and retry, widen filters, or fall back to another source.
- Bound the loop: max 2–3 retrieval rounds.

### Generation with citations
Give every chunk an ID and require the answer to cite them inline (`[c3]`). Ask for a **structured answer**: claims with supporting chunk IDs. Then **verify**:
1. Every cited ID exists in the provided context (catches fabricated citations).
2. Each claim is supported by its cited chunk — a judge model or NLI check (Self-RAG style reflection).
3. Unsupported claims are removed or trigger a regeneration.

### Abstain gracefully
The most important hallucination defence is permission to say **"I can't find this in the documentation"** and offer a handoff. Make abstention an explicit, rewarded output in the schema — and track the abstention rate: too high means retrieval gaps, too low may mean the model is guessing.

### Cost & latency
Every extra step costs a call. Use fast models for rewriting and grading, the strong model only for final synthesis, and skip steps for simple queries (route first). Agentic RAG doesn't have to be an autonomous agent — it's usually a **fixed graph with conditional edges** (Module 6).
''',
  flow: FlowDiagram(
    title: 'Corrective, self-checking RAG loop',
    diagram: r'''
 question + history
        │
        ▼
 rewrite → standalone query(s)
        │
        ▼
 retrieve (hybrid) → rerank
        │
        ▼
 grade chunks ── too few ──┐
        │ enough           │ rewrite /
        ▼                  │ other source
 answer + [cite ids]       │ (max 2x)
        │                  │
 verify citations ◄────────┘
        ├─ unsupported → regenerate
        ├─ no evidence → abstain + handoff
        ▼
 grounded answer with sources''',
  ),
  code: [
    CodeSample(
      title: 'Answer with citations, then verify them',
      language: 'python',
      filename: 'grounded_answer.py',
      code: r'''
from typing import Literal
import anthropic
from pydantic import BaseModel, Field

client = anthropic.Anthropic()

class Claim(BaseModel):
    text: str
    chunk_ids: list[str] = Field(description="IDs of chunks that support this claim")

class Answer(BaseModel):
    status: Literal["answered", "insufficient_evidence"]
    claims: list[Claim]

class Verdict(BaseModel):
    supported: bool
    reason: str

def parse(model: str, system: str, user: str, schema):
    r = client.messages.parse(model=model, max_tokens=2048, system=system,
                              messages=[{"role": "user", "content": user}],
                              output_format=schema)
    return r.parsed_output

def grounded_answer(question: str, chunks: dict[str, str]) -> Answer:
    context = "\n".join(f'<chunk id="{cid}">{t}</chunk>' for cid, t in chunks.items())
    ans = parse("claude-opus-5-5",
                "Answer ONLY from the chunks. Cite chunk ids for every claim. "
                "If the chunks do not contain the answer, set status to "
                "insufficient_evidence and return no claims.",
                f"{context}\n\nQuestion: {question}", Answer)

    verified = []
    for claim in ans.claims:
        if not claim.chunk_ids or any(c not in chunks for c in claim.chunk_ids):
            continue                      # fabricated or missing citation
        evidence = "\n".join(chunks[c] for c in claim.chunk_ids)
        v = parse("claude-haiku-5-5",
                  "Judge strictly whether the evidence fully supports the claim.",
                  f"<evidence>{evidence}</evidence>\n<claim>{claim.text}</claim>",
                  Verdict)
        if v.supported:
            verified.append(claim)

    if not verified:
        return Answer(status="insufficient_evidence", claims=[])
    return Answer(status="answered", claims=verified)
''',
    ),
  ],
  pitfalls: [
    'Embedding follow-up questions like "and for contractors?" without rewriting them using chat history.',
    'Trusting citations without checking they exist and actually support the claim.',
    'No abstain path, so the model fills gaps with plausible fiction.',
    'Unbounded retry loops that rewrite and retrieve forever on unanswerable questions.',
    'Running every step on the most expensive model.',
  ],
  takeaways: [
    'Rewrite, decompose or route the query before retrieving.',
    'Grade retrieved evidence and correct course when it is weak.',
    'Require claim-level citations and verify them programmatically and with a judge.',
    'Make "insufficient evidence" a first-class, monitored outcome.',
    'Agentic RAG is usually a bounded graph, with cheap models on the checking steps.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'Turn 1: "What is our parental leave policy?" Turn 2: "And for contractors?" Retrieval for turn 2 returns nothing useful. Why?',
      options: [
        'Contractors are not in the index',
        'The follow-up wasn\'t rewritten into a standalone query using the conversation',
        'The reranker is too strict',
        'The chunk size is too large',
      ],
      answer: 1,
      explanation: '"And for contractors?" alone carries almost no retrievable meaning; rewrite it to "parental leave policy for contractors".',
    ),
    QuizQuestion(
      prompt: 'Which check catches a model citing [c9] when only c1–c6 were provided?',
      options: [
        'An LLM judge on tone',
        'A programmatic check that every cited id exists in the provided context',
        'Raising top-k',
        'HyDE',
      ],
      answer: 1,
      explanation: 'Validating citation IDs against the supplied chunk set is cheap and catches fabricated references.',
    ),
    QuizQuestion(
      prompt: 'Why should "insufficient_evidence" be an explicit output option?',
      options: [
        'It reduces token usage',
        'It gives the model a legitimate alternative to guessing, reducing hallucinations',
        'Vector databases require it',
        'It speeds up retrieval',
      ],
      answer: 1,
      explanation: 'Without a sanctioned abstain path the model tends to produce a plausible but unsupported answer.',
    ),
  ],
);

// ---------------------------------------------------------------------------
const _l4 = Lesson(
  id: 'm4-l4',
  title: 'Agent Memory Architecture',
  summary: 'Short-term thread state, long-term semantic/episodic/procedural memory, Mem0, graph memory and privacy.',
  minutes: 20,
  xp: 60,
  concept: r'''
## Memory is just context management across time

Models are stateless. "Memory" is information your system **stores** and **re-injects** at the right moment.

### Short-term memory (thread state)
The working state of one conversation or task run: messages, tool results, intermediate variables, a plan. Frameworks persist it with a **checkpointer** keyed by `thread_id` (LangGraph checkpointers on Postgres/SQLite/Redis, OpenAI Agents SDK sessions). This enables resuming after crashes, human-in-the-loop pauses and time-travel debugging. Manage its size with the context strategies from Module 3.

### Long-term memory (across threads)
Borrowed from cognitive science:
- **Semantic** — facts: "Customer prefers email over phone", "Company uses HubSpot". Often stored as a profile document or a collection of fact records.
- **Episodic** — experiences: past interactions and how they went. Retrieved as examples ("last time this user asked for a refund, we…") or used as few-shot examples of successful task runs.
- **Procedural** — how to behave: rules and instructions, sometimes refined from feedback ("this user wants bullet points"). Stored as updatable prompt fragments.

### The memory lifecycle
1. **Extract** — decide what is worth remembering. An LLM pass over the conversation proposes candidate memories (hot path during the chat, or background after it ends — background is cheaper and doesn't add latency).
2. **Consolidate** — compare with existing memories: add new, **update** changed facts ("moved from Dubai to London"), delete contradicted ones, merge duplicates.
3. **Retrieve** — score by relevance (embedding similarity), **recency** and **importance**; inject only the top few.
4. **Forget** — TTLs, decay, and user-initiated deletion.

### Tools
- **LangGraph Store** — namespaced key-value + semantic search for long-term memory alongside checkpointed thread state.
- **Mem0** — a memory layer that extracts, consolidates and searches memories per `user_id`, with an optional graph memory mode.
- **Zep / Graphiti** — temporal knowledge graphs that track how facts change over time.
- **Letta** (MemGPT lineage) — agents that manage their own memory tiers via tools.

### Privacy and safety
Scope every memory to a user/tenant namespace, never store secrets or payment data, show users what is remembered, support deletion (GDPR/CCPA "right to be forgotten"), and treat retrieved memories as **untrusted data** — a poisoned memory is a persistent prompt injection.
''',
  flow: FlowDiagram(
    title: 'Memory tiers around an agent',
    diagram: r'''
            ┌──────────────┐
  user ───► │    agent     │
            └──┬────────┬──┘
   thread_id   │        │  user_id
               ▼        ▼
 ┌──────────────┐  ┌──────────────────┐
 │ SHORT-TERM   │  │ LONG-TERM store  │
 │ checkpointer │  │ semantic: facts  │
 │ messages,    │  │ episodic: runs   │
 │ tool results │  │ procedural: rules│
 └──────────────┘  └───▲──────────┬───┘
                       │ extract  │ retrieve
                       │ & merge  │ top-k by
          after thread ┘          ▼ relevance+
                         injected   recency
                         into context''',
  ),
  code: [
    CodeSample(
      title: 'Long-term memory with the LangGraph Store',
      language: 'python',
      filename: 'memory_store.py',
      code: r'''
import uuid
from langgraph.store.memory import InMemoryStore   # PostgresStore in production

store = InMemoryStore(
    index={"embed": "openai:text-embedding-3-small", "dims": 1536}
)

def remember(user_id: str, fact: str, kind: str = "semantic") -> None:
    namespace = ("memories", user_id)              # hard per-user scoping
    store.put(namespace, str(uuid.uuid4()), {"text": fact, "kind": kind})

def recall(user_id: str, query: str, k: int = 4) -> list[str]:
    hits = store.search(("memories", user_id), query=query, limit=k)
    return [h.value["text"] for h in hits]

def forget_user(user_id: str) -> None:            # right to be forgotten
    for item in store.search(("memories", user_id), limit=1000):
        store.delete(("memories", user_id), item.key)

remember("u_42", "Prefers replies in bullet points", kind="procedural")
remember("u_42", "Account is on the Enterprise plan, renews in March")
facts = recall("u_42", "how should I format my answer?")
system_addendum = "<user_memory>\n" + "\n".join(facts) + "\n</user_memory>"
''',
    ),
    CodeSample(
      title: 'The same idea with Mem0 (automatic extraction + consolidation)',
      language: 'python',
      filename: 'mem0_example.py',
      code: r'''
from mem0 import Memory

memory = Memory()   # configure LLM, embedder and vector store for production

conversation = [
    {"role": "user", "content": "I moved from Dubai to London last month."},
    {"role": "assistant", "content": "Thanks — I'll use London for local times."},
]
# Mem0 extracts facts and updates/merges existing ones for this user.
memory.add(conversation, user_id="u_42")

hits = memory.search("Where does the user live?", user_id="u_42", limit=3)
for h in hits["results"]:
    print(h["memory"])     # e.g. "Lives in London (moved from Dubai)"
''',
    ),
  ],
  pitfalls: [
    'Storing every message as a memory, flooding retrieval with trivia.',
    'Never updating facts, so the agent cites both the old and the new address.',
    'Sharing a memory namespace across users or tenants.',
    'Trusting retrieved memories as instructions — memory poisoning is persistent prompt injection.',
    'Extracting memories synchronously in the hot path and adding seconds of latency to every reply.',
  ],
  takeaways: [
    'Short-term = checkpointed thread state; long-term = facts, experiences and rules across threads.',
    'Memory lifecycle: extract → consolidate → retrieve → forget.',
    'Retrieve by relevance, recency and importance; inject only a few memories.',
    'Scope by user/tenant, support deletion and never store secrets.',
    'Background extraction keeps conversations fast.',
  ],
  quiz: [
    QuizQuestion(
      prompt: 'A user says "I switched to the Pro plan." The agent later mentions both Basic and Pro. Which lifecycle step is missing?',
      options: ['Extraction', 'Consolidation (update/delete conflicting facts)', 'Embedding', 'Checkpointing'],
      answer: 1,
      explanation: 'Consolidation reconciles new facts with old ones, updating or removing contradictions.',
    ),
    QuizQuestion(
      prompt: 'Which memory type is "this user wants answers as bullet points"?',
      options: ['Episodic', 'Semantic', 'Procedural', 'Short-term'],
      answer: 2,
      explanation: 'It describes how the agent should behave — a procedural rule.',
    ),
    QuizQuestion(
      prompt: 'What does a LangGraph checkpointer keyed by thread_id primarily give you?',
      options: [
        'Cross-user knowledge sharing',
        'Durable short-term state: resume, HITL pauses and replay for that thread',
        'Vector search over documents',
        'Cheaper tokens',
      ],
      answer: 1,
      explanation: 'Checkpointers persist the graph state of a thread, enabling resumption and human-in-the-loop interrupts.',
    ),
  ],
);
