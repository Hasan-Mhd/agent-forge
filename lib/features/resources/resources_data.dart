import '../../data/curriculum/models.dart';

enum ResourcePlatform {
  deeplearningAi('DeepLearning.AI'),
  coursera('Coursera'),
  youtube('YouTube'),
  udemy('Udemy'),
  docs('Official Docs'),
  article('Articles');

  const ResourcePlatform(this.label);
  final String label;
}

enum ResourceCost {
  free('Free'),
  paid('Paid');

  const ResourceCost(this.label);
  final String label;
}

class LearningResource {
  const LearningResource({
    required this.id,
    required this.title,
    required this.provider,
    required this.platform,
    required this.cost,
    required this.level,
    required this.url,
    required this.description,
    required this.module,
    this.note,
  });

  /// Stable id; the study-queue bookmark key is `res:<id>`.
  final String id;
  final String title;
  final String provider;
  final ResourcePlatform platform;
  final ResourceCost cost;
  final Level level;

  /// Verified URL (final destination after redirects, checked Nov 2026).
  final String url;
  final String description;

  /// Curriculum module (1–8) this resource supports best.
  final int module;
  final String? note;

  String get bookmarkId => 'res:$id';
}

const _dlai = ResourcePlatform.deeplearningAi;
const _yt = ResourcePlatform.youtube;
const _docs = ResourcePlatform.docs;
const _free = ResourceCost.free;
const _paid = ResourceCost.paid;
const _b = Level.beginner;
const _i = Level.intermediate;
const _a = Level.advanced;

const learningResources = <LearningResource>[
  // ------------------------------------------------------- DeepLearning.AI
  LearningResource(
    id: 'dlai-prompt-eng',
    title: 'ChatGPT Prompt Engineering for Developers',
    provider: 'DeepLearning.AI · Isa Fulford & Andrew Ng',
    platform: _dlai, cost: _free, level: _b, module: 3,
    url: 'https://www.deeplearning.ai/courses/chatgpt-prompt-eng',
    description: 'Short course on writing clear instructions, iterating on prompts and using LLMs for summarising, inferring, transforming and expanding text.',
  ),
  LearningResource(
    id: 'dlai-building-systems',
    title: 'Building Systems with the ChatGPT API',
    provider: 'DeepLearning.AI · Isa Fulford & Andrew Ng',
    platform: _dlai, cost: _free, level: _b, module: 1,
    url: 'https://www.deeplearning.ai/courses/chatgpt-building-system',
    description: 'Multi-step LLM pipelines: classification, moderation, chain-of-thought, prompt chaining and evaluating outputs.',
  ),
  LearningResource(
    id: 'dlai-langgraph',
    title: 'AI Agents in LangGraph',
    provider: 'DeepLearning.AI · Harrison Chase & Rotem Weiss',
    platform: _dlai, cost: _free, level: _i, module: 6,
    url: 'https://www.deeplearning.ai/courses/ai-agents-in-langgraph',
    description: 'Build an agent from scratch, then rebuild it in LangGraph with persistence, streaming and human-in-the-loop.',
  ),
  LearningResource(
    id: 'dlai-crewai',
    title: 'Multi AI Agent Systems with crewAI',
    provider: 'DeepLearning.AI · João Moura',
    platform: _dlai, cost: _free, level: _i, module: 6,
    url: 'https://www.deeplearning.ai/courses/multi-ai-agent-systems-with-crewai',
    description: 'Role-based agents, tasks, tools and crews for research, support and business automation use cases.',
  ),
  LearningResource(
    id: 'dlai-mcp',
    title: 'MCP: Build Rich-Context AI Apps with Anthropic',
    provider: 'DeepLearning.AI · Anthropic',
    platform: _dlai, cost: _free, level: _i, module: 5,
    url: 'https://www.deeplearning.ai/courses/mcp-build-rich-context-ai-apps-with-anthropic',
    description: 'Model Context Protocol architecture, building MCP servers and clients, and connecting them to AI apps.',
  ),
  LearningResource(
    id: 'dlai-advanced-rag',
    title: 'Building and Evaluating Advanced RAG',
    provider: 'DeepLearning.AI · LlamaIndex & TruEra',
    platform: _dlai, cost: _free, level: _i, module: 4,
    url: 'https://www.deeplearning.ai/courses/building-evaluating-advanced-rag',
    description: 'Sentence-window and auto-merging retrieval plus the RAG triad of evaluation metrics.',
  ),
  LearningResource(
    id: 'dlai-agent-memory',
    title: 'Long-Term Agentic Memory with LangGraph',
    provider: 'DeepLearning.AI · Harrison Chase',
    platform: _dlai, cost: _free, level: _a, module: 4,
    url: 'https://www.deeplearning.ai/courses/long-term-agentic-memory-with-langgraph',
    description: 'Semantic, episodic and procedural memory for agents, built on LangGraph\'s memory store.',
  ),
  LearningResource(
    id: 'dlai-eval-agents',
    title: 'Evaluating AI Agents',
    provider: 'DeepLearning.AI · Arize AI',
    platform: _dlai, cost: _free, level: _a, module: 7,
    url: 'https://www.deeplearning.ai/courses/evaluating-ai-agents',
    description: 'Tracing agents, evaluating skills and trajectories, LLM-as-a-judge and running structured experiments.',
  ),
  LearningResource(
    id: 'dlai-agentic-ai',
    title: 'Agentic AI',
    provider: 'DeepLearning.AI · Andrew Ng',
    platform: _dlai, cost: _paid, level: _i, module: 6,
    url: 'https://www.deeplearning.ai/courses/agentic-ai',
    description: 'Andrew Ng\'s full course on agentic design patterns: reflection, tool use, planning and multi-agent workflows, with evaluation.',
    note: 'Check the course page for current access options.',
  ),

  // ------------------------------------------------------------- Coursera
  LearningResource(
    id: 'coursera-genai-llms',
    title: 'Generative AI with Large Language Models',
    provider: 'Coursera · DeepLearning.AI & AWS',
    platform: ResourcePlatform.coursera, cost: _free, level: _i, module: 1,
    url: 'https://www.coursera.org/learn/generative-ai-with-llms',
    description: 'How LLMs work, the generative AI project lifecycle, fine-tuning and RLHF, and deployment considerations.',
    note: 'Free to audit; the certificate is paid.',
  ),
  LearningResource(
    id: 'coursera-rag',
    title: 'Retrieval Augmented Generation (RAG)',
    provider: 'Coursera · DeepLearning.AI',
    platform: ResourcePlatform.coursera, cost: _free, level: _i, module: 4,
    url: 'https://www.coursera.org/learn/retrieval-augmented-generation-rag',
    description: 'Retrievers, vector databases, hybrid search, prompt design for RAG and evaluating production RAG systems.',
    note: 'Free to audit; the certificate is paid.',
  ),
  LearningResource(
    id: 'coursera-ai-everyone',
    title: 'AI For Everyone',
    provider: 'Coursera · Andrew Ng',
    platform: ResourcePlatform.coursera, cost: _free, level: _b, module: 8,
    url: 'https://www.coursera.org/learn/ai-for-everyone',
    description: 'Non-technical framing of what AI can do, how to pick projects and how to work with stakeholders — useful for client conversations.',
    note: 'Free to audit; the certificate is paid.',
  ),

  // -------------------------------------------------------------- YouTube
  LearningResource(
    id: 'yt-karpathy-intro',
    title: 'Intro to Large Language Models',
    provider: 'YouTube · Andrej Karpathy',
    platform: _yt, cost: _free, level: _b, module: 1,
    url: 'https://www.youtube.com/watch?v=zjkBMFhNj_g',
    description: 'One-hour talk on what LLMs are, how they are trained, where they are going and their security challenges.',
  ),
  LearningResource(
    id: 'yt-karpathy-deep-dive',
    title: 'Deep Dive into LLMs like ChatGPT',
    provider: 'YouTube · Andrej Karpathy',
    platform: _yt, cost: _free, level: _i, module: 1,
    url: 'https://www.youtube.com/watch?v=7xTGNNLPyMI',
    description: 'Long-form walkthrough of the full stack: data, tokenization, pre-training, post-training, hallucinations and tool use.',
  ),
  LearningResource(
    id: 'yt-karpathy',
    title: 'Andrej Karpathy (channel)',
    provider: 'YouTube',
    platform: _yt, cost: _free, level: _i, module: 1,
    url: 'https://www.youtube.com/@AndrejKarpathy',
    description: 'Neural networks and LLM fundamentals from first principles, including building GPT and a tokenizer from scratch.',
  ),
  LearningResource(
    id: 'yt-langchain',
    title: 'LangChain (channel)',
    provider: 'YouTube',
    platform: _yt, cost: _free, level: _i, module: 6,
    url: 'https://www.youtube.com/@LangChain',
    description: 'Official LangGraph, LangSmith and agent-architecture tutorials and conference talks.',
  ),
  LearningResource(
    id: 'yt-ebbelaar',
    title: 'Dave Ebbelaar (channel)',
    provider: 'YouTube',
    platform: _yt, cost: _free, level: _i, module: 6,
    url: 'https://www.youtube.com/@daveebbelaar',
    description: 'Practical Python AI engineering: building agents without heavy frameworks, structured outputs and freelance AI work.',
  ),
  LearningResource(
    id: 'yt-cole-medin',
    title: 'Cole Medin (channel)',
    provider: 'YouTube',
    platform: _yt, cost: _free, level: _i, module: 2,
    url: 'https://www.youtube.com/@ColeMedin',
    description: 'n8n AI agents, local AI stacks, RAG and agentic coding workflows with full builds.',
  ),
  LearningResource(
    id: 'yt-matt-williams',
    title: 'Matt Williams (channel)',
    provider: 'YouTube',
    platform: _yt, cost: _free, level: _b, module: 1,
    url: 'https://www.youtube.com/@technovangelist',
    description: 'Running local models with Ollama, model selection and practical local-AI tips from a former Ollama maintainer.',
  ),
  LearningResource(
    id: 'yt-networkchuck',
    title: 'NetworkChuck (channel)',
    provider: 'YouTube',
    platform: _yt, cost: _free, level: _b, module: 8,
    url: 'https://www.youtube.com/@NetworkChuck',
    description: 'Approachable Docker, self-hosting, networking and local-AI setup videos.',
  ),
  LearningResource(
    id: 'yt-anthropic',
    title: 'Anthropic (channel)',
    provider: 'YouTube',
    platform: _yt, cost: _free, level: _i, module: 5,
    url: 'https://www.youtube.com/@anthropic-ai',
    description: 'Talks on building with Claude, MCP, agents, prompting and AI safety research.',
  ),
  LearningResource(
    id: 'yt-openai',
    title: 'OpenAI (channel)',
    provider: 'YouTube',
    platform: _yt, cost: _free, level: _i, module: 6,
    url: 'https://www.youtube.com/@OpenAI',
    description: 'Developer livestreams and launches covering the Agents SDK, tools and model capabilities.',
  ),
  LearningResource(
    id: 'yt-n8n',
    title: 'n8n (channel)',
    provider: 'YouTube',
    platform: _yt, cost: _free, level: _b, module: 2,
    url: 'https://www.youtube.com/@n8n-io',
    description: 'Official n8n tutorials: AI Agent node, workflows, self-hosting and community builds.',
  ),

  // ---------------------------------------------------------------- Udemy
  LearningResource(
    id: 'udemy-agents',
    title: 'Udemy search: AI Agents courses',
    provider: 'Udemy',
    platform: ResourcePlatform.udemy, cost: _paid, level: _i, module: 6,
    url: 'https://www.udemy.com/courses/search/?q=ai%20agents',
    description: 'Search results for AI agent bootcamps. Sort by rating and check the last-updated date — this field moves fast.',
    note: 'Search link — pick a course updated in the last 6 months.',
  ),
  LearningResource(
    id: 'udemy-langgraph',
    title: 'Udemy search: LangGraph courses',
    provider: 'Udemy',
    platform: ResourcePlatform.udemy, cost: _paid, level: _a, module: 6,
    url: 'https://www.udemy.com/courses/search/?q=langgraph',
    description: 'Search results for LangGraph courses covering stateful agents, checkpointers and multi-agent graphs.',
    note: 'Search link — confirm the course uses LangGraph 1.x APIs.',
  ),
  LearningResource(
    id: 'udemy-n8n',
    title: 'Udemy search: n8n automation courses',
    provider: 'Udemy',
    platform: ResourcePlatform.udemy, cost: _paid, level: _b, module: 2,
    url: 'https://www.udemy.com/courses/search/?q=n8n',
    description: 'Search results for n8n workflow and AI-automation courses for building client automations.',
    note: 'Search link.',
  ),
  LearningResource(
    id: 'udemy-llm-eng',
    title: 'Udemy search: LLM engineering bootcamps',
    provider: 'Udemy',
    platform: ResourcePlatform.udemy, cost: _paid, level: _i, module: 1,
    url: 'https://www.udemy.com/courses/search/?q=llm%20engineering',
    description: 'Search results for end-to-end LLM engineering bootcamps: APIs, RAG, fine-tuning and deployment.',
    note: 'Search link.',
  ),

  // --------------------------------------------------------- Official docs
  LearningResource(
    id: 'doc-mcp',
    title: 'Model Context Protocol documentation',
    provider: 'modelcontextprotocol.io',
    platform: _docs, cost: _free, level: _i, module: 5,
    url: 'https://modelcontextprotocol.io/',
    description: 'Specification, architecture, SDKs and guides for building MCP servers and clients.',
  ),
  LearningResource(
    id: 'doc-langgraph',
    title: 'LangGraph documentation',
    provider: 'LangChain',
    platform: _docs, cost: _free, level: _i, module: 6,
    url: 'https://docs.langchain.com/oss/python/langgraph/overview',
    description: 'StateGraph, persistence, durable execution, interrupts, memory and deployment.',
  ),
  LearningResource(
    id: 'doc-crewai',
    title: 'CrewAI documentation',
    provider: 'CrewAI',
    platform: _docs, cost: _free, level: _i, module: 6,
    url: 'https://docs.crewai.com/',
    description: 'Agents, tasks, crews, Flows, tools, memory and knowledge.',
  ),
  LearningResource(
    id: 'doc-pydanticai',
    title: 'Pydantic AI documentation',
    provider: 'Pydantic',
    platform: _docs, cost: _free, level: _i, module: 6,
    url: 'https://pydantic.dev/docs/ai/overview/',
    description: 'Typed agents, dependency injection, tools, output validation, testing and Logfire instrumentation.',
  ),
  LearningResource(
    id: 'doc-openai-agents',
    title: 'OpenAI Agents SDK documentation',
    provider: 'OpenAI',
    platform: _docs, cost: _free, level: _i, module: 6,
    url: 'https://openai.github.io/openai-agents-python/',
    description: 'Agents, tools, handoffs, guardrails, sessions and tracing in Python.',
  ),
  LearningResource(
    id: 'doc-claude-agent-sdk',
    title: 'Claude Agent SDK documentation',
    provider: 'Anthropic',
    platform: _docs, cost: _free, level: _a, module: 6,
    url: 'https://code.claude.com/docs/en/agent-sdk/overview',
    description: 'The Claude Code harness as a library: built-in tools, subagents, hooks, permissions and MCP.',
  ),
  LearningResource(
    id: 'doc-adk',
    title: 'Google Agent Development Kit (ADK) docs',
    provider: 'Google',
    platform: _docs, cost: _free, level: _i, module: 6,
    url: 'https://adk.dev/',
    description: 'LLM agents, workflow agents, tools, the dev UI, evaluation and deployment.',
  ),
  LearningResource(
    id: 'doc-ms-agent-framework',
    title: 'Microsoft Agent Framework documentation',
    provider: 'Microsoft Learn',
    platform: _docs, cost: _free, level: _a, module: 6,
    url: 'https://learn.microsoft.com/en-us/agent-framework/',
    description: 'The successor to AutoGen and Semantic Kernel: agents, workflows and Azure AI Foundry integration.',
  ),
  LearningResource(
    id: 'doc-n8n',
    title: 'n8n documentation',
    provider: 'n8n',
    platform: _docs, cost: _free, level: _b, module: 2,
    url: 'https://docs.n8n.io/',
    description: 'Nodes, expressions, AI Agent node, hosting, queue mode and scaling.',
  ),
  LearningResource(
    id: 'doc-claude-prompting',
    title: 'Claude prompt engineering guide',
    provider: 'Anthropic',
    platform: _docs, cost: _free, level: _b, module: 3,
    url: 'https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/overview',
    description: 'Official prompting techniques: clarity, examples, XML tags, chaining and long-context tips.',
  ),
  LearningResource(
    id: 'doc-openai-function-calling',
    title: 'OpenAI function calling guide',
    provider: 'OpenAI',
    platform: _docs, cost: _free, level: _i, module: 5,
    url: 'https://developers.openai.com/api/docs/guides/function-calling',
    description: 'Defining tools, strict schemas, parallel calls and handling tool results.',
  ),
  LearningResource(
    id: 'doc-qdrant',
    title: 'Qdrant documentation',
    provider: 'Qdrant',
    platform: _docs, cost: _free, level: _i, module: 4,
    url: 'https://qdrant.tech/documentation/',
    description: 'Collections, payload filtering, sparse and hybrid queries, quantisation and deployment.',
  ),
  LearningResource(
    id: 'doc-pgvector',
    title: 'pgvector',
    provider: 'GitHub',
    platform: _docs, cost: _free, level: _i, module: 4,
    url: 'https://github.com/pgvector/pgvector',
    description: 'Vector similarity search for Postgres: HNSW and IVFFlat indexes, distance operators and tuning.',
  ),
  LearningResource(
    id: 'doc-pinecone',
    title: 'Pinecone documentation',
    provider: 'Pinecone',
    platform: _docs, cost: _free, level: _i, module: 4,
    url: 'https://docs.pinecone.io/home',
    description: 'Serverless indexes, namespaces, hybrid search and integrated reranking.',
  ),
  LearningResource(
    id: 'doc-chroma',
    title: 'Chroma documentation',
    provider: 'Chroma',
    platform: _docs, cost: _free, level: _b, module: 4,
    url: 'https://docs.trychroma.com/docs/overview/introduction',
    description: 'Embedded and client-server vector store for prototypes and small apps.',
  ),
  LearningResource(
    id: 'doc-ragas',
    title: 'Ragas documentation',
    provider: 'Ragas',
    platform: _docs, cost: _free, level: _a, module: 7,
    url: 'https://docs.ragas.io/en/stable/',
    description: 'RAG and agent evaluation metrics: faithfulness, context precision/recall and test-set generation.',
  ),
  LearningResource(
    id: 'doc-promptfoo',
    title: 'promptfoo documentation',
    provider: 'promptfoo',
    platform: _docs, cost: _free, level: _i, module: 3,
    url: 'https://www.promptfoo.dev/docs/intro/',
    description: 'Prompt regression testing, model comparisons, CI integration and LLM red-teaming.',
  ),
  LearningResource(
    id: 'doc-phoenix',
    title: 'Arize Phoenix documentation',
    provider: 'Arize',
    platform: _docs, cost: _free, level: _i, module: 7,
    url: 'https://arize.com/docs/phoenix',
    description: 'Open-source OpenTelemetry tracing, evals and experiments for LLM apps.',
  ),
  LearningResource(
    id: 'doc-langsmith',
    title: 'LangSmith observability docs',
    provider: 'LangChain',
    platform: _docs, cost: _free, level: _i, module: 7,
    url: 'https://docs.langchain.com/langsmith/observability',
    description: 'Tracing, datasets, evaluations and monitoring with or without LangChain.',
  ),
  LearningResource(
    id: 'doc-owasp-llm',
    title: 'OWASP Top 10 for LLM Applications',
    provider: 'OWASP GenAI Security Project',
    platform: _docs, cost: _free, level: _i, module: 7,
    url: 'https://genai.owasp.org/llm-top-10/',
    description: 'The industry-standard list of LLM application risks with mitigations.',
  ),

  // -------------------------------------------------------------- Articles
  LearningResource(
    id: 'art-effective-agents',
    title: 'Building effective agents',
    provider: 'Anthropic',
    platform: ResourcePlatform.article, cost: _free, level: _i, module: 6,
    url: 'https://www.anthropic.com/research/building-effective-agents',
    description: 'Workflows vs agents and the core patterns — prompt chaining, routing, parallelisation, orchestrator-workers, evaluator-optimizer.',
  ),
  LearningResource(
    id: 'art-context-engineering',
    title: 'Effective context engineering for AI agents',
    provider: 'Anthropic',
    platform: ResourcePlatform.article, cost: _free, level: _a, module: 3,
    url: 'https://www.anthropic.com/research/effective-context-engineering-for-ai-agents',
    description: 'Treating context as a finite resource: compaction, structured notes, sub-agents and just-in-time retrieval.',
  ),
  LearningResource(
    id: 'art-lethal-trifecta',
    title: 'The lethal trifecta for AI agents',
    provider: 'Simon Willison',
    platform: ResourcePlatform.article, cost: _free, level: _i, module: 7,
    url: 'https://simonwillison.net/2025/Jun/16/the-lethal-trifecta/',
    description: 'Why private data + untrusted content + external communication enables data theft, and how to design around it.',
  ),
];
