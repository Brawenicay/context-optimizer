# AI Engineering Knowledge Base - Index

Distilled from https://github.com/rohitg00/ai-engineering-from-scratch (MIT), read from `docs/en.md` of each lesson.
Each entry cites its source path and says what code was or was not read. Treat entries as notes, and open the cited source when exactness matters.

**Start with `knowledge/PLAYBOOK.md`** (12 core laws + decision rules, quality rules and checklists per area). Use the tables below only to reach the detailed entries.

## Coverage
| Phase | Lessons | Status | Files |
|---|---|---|---|
| 11 LLM Engineering | 01-17 | done | parts/p11-a.md (01-06), p11-b.md (07-12), p11-c.md (13-17) |
| 13 Tools & Protocols | 01-31 | done | parts/p13-a.md (01-10), p13-b.md (11-19), p13-c.md (20-31) |
| 13 Reverse engineering | 32-45 | NOT read (out of scope) | - |
| 14 Agent Engineering | 01-54 | done | parts/p14-a.md (01-15), p14-b.md (16-30), p14-c.md (31-42), p14-d.md (43-54) |
| 0-10, 12, 15-19 | - | NOT read yet | - |

## Task -> where to look
| I am building / deciding... | Open |
|---|---|
| Prompts, few-shot, CoT, sampling settings | p11-a (01, 02) |
| Typed/JSON output from an LLM | p11-a (03), p13-a (04) |
| Embeddings, chunking, RAG, advanced RAG | p11-a (04, 06), p11-b (07) |
| Context window budget, history, memory | p11-a (05), p14-a (07-09) |
| Fine-tuning / LoRA | p11-b (08) |
| Function/tool calling across providers | p11-b (09), p13-a (01-05), p14-a (06) |
| Evaluation, guardrails | p11-b (10, 12), p14-b (30) |
| Caching and cost | p11-b (11), p11-c (15) |
| Production LLM app | p11-c (13) |
| Agent loop, plan/execute, reflection | p14-a (01-05, 11, 12) |
| Agent frameworks (LangGraph, AutoGen, CrewAI, OpenAI/Claude SDK, Agno, Mastra) | p11-c (16, 17), p14-a (13-15), p14-b (16-18) |
| Building an MCP server/client, transports | p13-a (06-10), p11-c (14) |
| MCP advanced (sampling, roots, async tasks, apps) | p13-b (11-14) |
| MCP security, OAuth, gateways, registries, supply chain | p13-b (15-18), p13-c (30) |
| MCP reliability, conformance, versioning | p13-c (28, 29, 31) |
| A2A protocol | p13-b (19) |
| Agent Skills: discovery, routing, permissions, evals, packaging | p13-c (22, 24-27) |
| Tracing/observability, LLM routing layer | p13-c (20, 21), p14-b (23, 24) |
| Agent failure modes, prompt injection, runtimes | p14-b (26, 27, 29) |
| Multi-agent debate / orchestration | p14-b (25, 28) |
| Computer-use, voice agents, benchmarks | p14-b (19-22) |
| Making agents reliable in a repo (instructions, scope, verification gates, handoff) | p14-c (31-42) |
| Framing, planning, delegating, specs, metrics, pilots | p14-d (43-54) |

## How to use
1. Find the row, open only the cited part file and read the matching `## <lesson>` entries.
2. If a decision depends on an exact value, follow the entry's `Source:` path into the cloned course and read it.
3. If a topic is not covered above, say so; do not fill the gap from memory as if it were from the course.

## Known limits
- Code files were often read only in part (each entry's Source line states this).
- Vendor/benchmark numbers quoted in the course are claims from the source, not verified here.
- Notes are summaries; the lesson text is authoritative.
