# PLAYBOOK - build LLM/agent apps with high quality

Read this first for any LLM, RAG, tool-calling, MCP, Skills or agent build. Source: the ai-engineering-from-scratch course, phases 11, 13 (01-31), 14. Numbers marked "unverified" are lesson/vendor claims. Details live in `parts/*.md` (see "Open the detail when" in each section). Phases not yet read: 0-10, 12, 15-19.

## The 12 core laws (cross-cutting)
1. **Start with the simplest thing that can meet a measured bar.** Order: prompt -> RAG -> fine-tune (style/format only); plain code/workflow -> agent; single agent -> multi-agent; direct SDK calls -> framework. Escalate only when an eval shows the cheaper option fails. [p11 r1, p14 r1/r10]
2. **Define the eval before the build.** Success metric + eval set (>=200 cases for deploy decisions) + baseline per prompt/model version; CI blocks regressions. Every guardrail and every production failure becomes a test case. [p11 r17, p14 r13]
3. **Outcome before output.** Frame the user, situation, desired outcome, constraints and non-goals before choosing a solution; get evidence of the real workflow; ship the smallest slice that proves the claim. [p14 r17-18]
4. **Machine-consumed output is contract-enforced.** Schema mode / strict tool use / constrained decoding, then validate and retry with the error fed back (max 3). Schema-valid is not correct. [p11 r3, p13 r4]
5. **Everything the model reads from outside is data, not instructions.** Retrieved text, tool output, web/DOM, memory, tool descriptions, annotations, `clientInfo`. Only direct user messages grant permission. Limit each step to at most two of {untrusted input, sensitive data, consequential action}. [p11, p13 r2, p14 r11]
6. **Authorization lives in code, not in the model or in metadata.** Validate args server-side, check authz in the executor on every call, gate mutating/spending/user-data tools with confirmation + audit, never forward inbound tokens, never `eval` model code outside isolation. [p13 quality rules, p11]
7. **Every loop, retry, handoff and queue has a hard cap** (turns, hops, rounds, tokens, spend, timeouts) and a defined stop reason. Tool errors return as structured observations; the agent never infers success from silence. [p14 r2-3, p13]
8. **Verify against real state, not claims.** Deterministic gate on real artifacts (commands ran, exit code 0, no forbidden writes, coverage floor), then a read-only reviewer; the builder never grades its own work. Null/timeout exit = not progress. [p14 r15]
9. **Budget the context and the cost on purpose.** Per-component token caps, generation reserve, stable prefix first/volatile last, provider caching -> exact/semantic cache -> routing -> batch; breaker thresholds enforced (70/85/95%). [p11 r12-15]
10. **Make state durable and resumable.** Checkpoint full state, atomic writes, schema-version checks, idempotency keys for side effects; long sessions hand off a packet (next_action, failed attempts, open risks) at 50-75% context. [p14 r9, r16; p13 q-rules]
11. **Trace everything, store references not secrets.** OTel spans per run/tool/model call, request ids, prompt version, cost/latency/cache fields; content capture off by default, redact before hashing/logging. [p14, p13, p11]
12. **Rules need checks, claims need receipts.** A rule without a check function, severity and expiry is deleted; every factual claim cites file:line/log/test; thresholds are fixed before results are seen; label anything unverified as such. [p14 r14, quality rules]

## How to use this playbook on a task
1. Frame (law 3) -> pick the cheapest approach (law 1) -> write the eval (law 2).
2. Open the section for your area below; follow its Decision rules, then Build checklist.
3. Before release run the area's Ship checklist plus laws 5-8 as a final review.
4. When a decision depends on an exact value, open the cited `parts/` entry and its `Source:` path.


---

## Phase 11 - LLM engineering (prompting, structured output, RAG, context, fine-tuning, eval, cost, guardrails, production, frameworks)
Lesson refs: [L01]..[L17] = lessons 01-17 of 11-llm-engineering. Prices, model names, accuracy figures are lesson-time illustrations; re-check before relying on them.

### Decision rules
1. Escalation order for any capability gap: prompt -> RAG (knowledge) -> fine-tune (style/format/reasoning pattern only) (because FT costs $1k-100k+/run, goes stale, is untraceable; RAG ~$0.01-0.10/query, updates by re-index) [L06, L08].
2. Extraction/classification/code -> temp 0 / top-p 1; summarize/analyze 0.3; general Q&A 0.7; creative 1.0; never 1.5+. Set temperature OR top-p, not both [L01].
3. Need parseable output in prod -> schema mode / tool use (OpenAI `json_schema`, Anthropic tool `input_schema`, Gemini `response_schema`) or constrained decoding (Outlines, XGrammar); prompt-only "return JSON" is ~90% valid, prototype only. Still validate and retry <=3 with the error fed back (Instructor does this) because schema-valid != correct values [L03].
4. Reasoning escalation: few-shot (3-5 examples; one per label for many labels) -> few-shot CoT -> self-consistency N=5 at temp ~0.7 -> ToT/ReAct. Escalate only when single vs vote disagree or agreement <0.8 (>=4/5). Skip CoT prompts on reasoning models (o-series, R1) [L02].
5. Few-shot examples: pick by embedding similarity + label coverage (beats random by 5-15% on classification); 3 minimum signal, >5 diminishing [L02].
6. Task needs tools/grounding -> ReAct / function calling with max_steps ~5; large evaluatable search space (planning, puzzles) -> ToT (budget 10-40x tokens) [L02, L09].
7. Chunking default: 256-512 tokens, 50 overlap, k=5-10, cosine, normalized vectors; 64-128 loses context, 2048+ dilutes. Flat index OK to ~100K vectors, then HNSW/ANN [L04, L06].
8. Basic RAG fails on exact IDs ("E-4021"), vague queries, synonyms, big corpora -> hybrid BM25 (k1=1.2, b=0.75) + vector, RRF k=60, fetch 3x top_k per list; then rerank top-50 with a cross-encoder -> top-5. Weaviate alpha 0.3-0.7 [L07].
9. Vague/short query with poor raw retrieval -> HyDE or rewrite (+500-2000 ms, one LLM call); skip if latency-critical and retrieval fine. Index ~128-tok children, return ~512-tok parent; pre-filter by metadata before vector search [L07].
10. Memory/latency bound on vectors -> Matryoshka truncation (256 vs 1536 dims = 6x smaller, ~3-5% loss) or binary quantization (32x smaller, ~5-10% recall loss) + full-precision rescore of top-1000 [L04].
11. Fine-tune only after prompt+RAG failed: LoRA r=16, alpha=2r (32), target q_proj+v_proj, lr 2e-4, 3 epochs; r 4 classification / 8 single domain / 16 multi / 32 reasoning-code; >64 rarely worth it. VRAM-limited -> QLoRA (7B: ~6GB vs ~56GB full). Merge for one task, keep adapters separate for many tasks [L08].
12. Context budget per call: system <=500-1000, tools <=2000 (50-200 tok each; prune by intent, 60-80% savings), retrieved 2-10K, history 2-20K (summarize past ~5K tokens), query 100-500, generation reserve >=2-4K. Critical instructions first, query + best context last, weakest in the middle [L05, L01].
13. Stable prefix reused >=3 times within TTL -> provider prompt caching: Anthropic `cache_control` ephemeral (read 0.1x, write 1.25x, min 1,024 tok / 2,048 Haiku, 5 min or 1h at 2x write); OpenAI automatic (50% off, min 1,024); Gemini CachedContent (~25% read + storage, min 4,096 Flash/32,768 Pro). Target >80% read fraction after warmup [L15, L11].
14. Cost stack order: provider caching -> exact cache (temp 0 only, key = sha256 of model+messages+temp) -> semantic cache (threshold 0.92-0.95; linear scan <1,000 entries else vector index) -> model routing (40-70% saved) -> token-bucket per tier -> Batch API (50% off, 24h) for offline [L11, L13].
15. Budget breaker: 70% warn, 85% throttle to cheapest models, 95% cached-only. Must be ENFORCED, not just logged [L11].
16. Tool exposure: model emits JSON, YOUR code executes; allowlist tools, validate every arg, cap 10-20 calls/conversation, return structured errors `{error,message,code}` (model self-corrects), `tool_choice` forced only when upstream logic already picked the tool. Same tools for many hosts -> MCP server [L09, L14].
17. Eval gate: >=200 cases for deploy decisions (500+ close calls); CI 90% acc: n=50 ~19 pts wide, 100 ~12, 200 ~9, 500 ~5. Judge >= model under test, anchored 1-5 rubrics. Run on any PR touching prompts/LLM code; block if any criterion regresses (demo: diff < -0.3) [L10].
18. Framework: plain Python + SDK for <=2 LLM calls + a tool; LangGraph for resume/interrupt/human approval/parallel fanout/typed state; CrewAI role pipelines; AutoGen proposer-critic dialogue; Agno single agent + sessions. Prefer explicit routing over LLM-selected routing for high volume [L17].

### Non-negotiable quality rules
- Every output that code consumes is schema-enforced AND validated; important fields required, null explicit; keep nesting shallow (4+ levels err more) [L03].
- Force a parseable final-answer line (`The answer is N`) before voting; never fall back to "last number in text" silently [L02].
- Keep system prompt <~500 tokens, no contradictory instructions, user input in XML delimiters, key instructions at start AND end [L01].
- Query and index use the same embedding model; tune chunk size and k on your own queries by recall@k, not defaults [L04, L06].
- RAG prompt: "answer ONLY from context, else say you don't know", label `[Source n]`, keep metadata for citation; bad retrieval is worse than none [L06, L05].
- Treat retrieved text, tool output, and web content as DATA, never instructions; sanitize tool results [L09, L12].
- Wrap every LLM call in input + output guardrails, cheap checks first (length, rate, PII, injection classifier 5-20 ms, then LLM, then moderation/PII scrub); no single layer is enough [L12].
- Never `eval`/exec model-supplied code outside an isolated process/container; AST/char allowlists are teaching filters only [L09, L16].
- Validate tool args and wire the validator into the executor (the demo does not); cap loop iterations [L09].
- Keep eval data separate from prompt examples and fine-tune data; stratify results by category; store baseline per prompt version [L10].
- Retry only API failures (429/500/timeout) with backoff + jitter (1s doubling, max 3); do not retry guardrail blocks; degrade (skip RAG/cache) rather than crash [L13].
- Put stable content first, volatile (timestamps, user data) last; one cache breakpoint [L15].
- Per request log: request_id, user, template+version, model, in/out tokens, latency, cache_hit, guardrail result, cost, error; log blocked and failed requests too [L13, L11].
- Always cap input and output tokens and set a 30s timeout on external calls [L13].

### Build checklist
1. Define the task, success metric, and an eval set first (golden 50-100 + adversarial 20-50 + prod sample); write anchored rubrics [L10].
2. Write the prompt: role, task, audience, length, format, include/exclude, one example; temp from table; test at temp 0 across models [L01].
3. Choose the cheapest reasoning technique that meets the metric (few-shot -> CoT -> SC N=5) [L02].
4. Output contract: Pydantic/JSON Schema + provider schema mode or tool use + validate/retry loop [L03].
5. Knowledge: chunk (256-512/50) with metadata -> embed (benchmark models on own queries) -> index -> retrieve k=5-10 -> grounded prompt. Add hybrid + rerank only when measured recall needs it (compare vector, BM25, hybrid, hybrid+rerank on Recall@3/5/10) [L04, L06, L07].
6. Budget the context: per-component token caps, generation reserve, tool pruning, history summarization, lost-in-middle ordering [L05].
7. Tools: registry (name -> schema + fn), validate args, structured errors, iteration cap, concurrent parallel calls [L09].
8. Orchestration: explicit state machine (typed state, reducers, real checkpointer, approval interrupt before side effects) if multi-step; otherwise plain Python [L16, L17].
9. Cost layer: cache-friendly prompt layout, provider caching, exact/semantic cache, routing, rate limits, budget breaker [L11, L15].
10. Guardrail sandwich + hardened system prompt + content isolation [L12].
11. Service wiring: async, SSE streaming, retry/backoff, fallback chain, structured logs, cost tracker, eval logging [L13].
12. Only if prompt+RAG fail on style/format: LoRA/QLoRA with the defaults in rule 11 [L08].

### Ship checklist
- Eval suite >=200 cases passes vs baseline per criterion and per category; CI-gated on `prompts/**` and `src/llm/**` [L10].
- Red-team set (~100 attacks, 5 categories): per-category detection and false-positive rate measured; repeated-attempt alerting on [L12].
- `cache_read_input_tokens > 0` asserted on 2nd identical-prefix request; dashboard splits cached vs uncached tokens; hit-rate gate set [L15].
- Targets monitored: P50 <2s, P99 <10s, cache hit >30%, guardrail block <5%, cost/request <$0.01 (source targets) [L13].
- Fallback chain tested (primary -> alt model -> cheap model -> cached -> "unavailable"); 429/500/timeout paths exercised; vector store/cache outage degrades, not crashes [L13].
- Per-user rate limit (10-50 req/min) and token-bucket tiers; budget alerts 70/85/95% enforced; max input/output tokens set [L11, L13].
- API keys in env; CORS limited to prod domains; `/health` reports dependencies; load test 100 concurrent users [L13].
- Streaming forwards real provider chunks (not full response replayed) [L13].
- Mutating tools marked `destructiveHint`, approvals before side effects; MCP: auth/audience per request, localhost bind + Origin check [L14, L16].
- Cache keys include template/variables; guardrail-substituted or fallback apology text is NOT cached [L13].

### Top pitfalls
1. Fine-tuning (or full FT) when prompting/RAG would do; injecting facts via FT instead of RAG; catastrophic forgetting [L08].
2. Shipping on "vibes" (5 outputs), no baseline, single-metric optimization; a hallucination fix cut completeness 34% unnoticed for 11 days [L10].
3. Trusting schema validity: hallucinated values pass (price 299.99 vs $348); no validation/retry [L03].
4. Semantic-cache threshold too low (wrong hits), caching temp>0 or guardrail-replaced text; exact-cache read/write with different model names never hits [L11, L13].
5. Cache-busting prefix: timestamp at top, tool reorder between deploys, near-duplicate system text, block under minimum size, 1h TTL without enough reuse [L15].
6. Treating retrieved/tool content as instructions (indirect injection, markdown-image exfiltration); regex-only guardrails evaded by encoding/translation; over-blocking on single keywords [L12, L09].
7. Dumping the whole window (lost-in-the-middle, no generation reserve, stale history, irrelevant tools) [L05].
8. Missing `add_messages`/reducer in LangGraph (silent overwrite), no checkpointer, interrupt placed after the side effect; or reaching for a framework when two LLM calls suffice; unbounded tool loops [L16, L17, L09].

### Open the detail when
- Exact prompt patterns, sampling table, provider message formats -> parts/p11-a.md ## 11-llm-engineering/01-prompt-engineering
- ToT/ReAct/self-consistency numbers and escalation code -> parts/p11-a.md ## 11-llm-engineering/02-few-shot-cot
- Embedding model table, chunking, Matryoshka/binary quantization -> parts/p11-a.md ## 11-llm-engineering/04-embeddings
- Token budget code, lost-in-middle reorder, tool pruning -> parts/p11-a.md ## 11-llm-engineering/05-context-engineering
- BM25/RRF/rerank/HyDE/parent-child specifics -> parts/p11-b.md ## phases/11-llm-engineering/07-advanced-rag
- LoRA rank/target tables, QLoRA memory and HF config -> parts/p11-b.md ## phases/11-llm-engineering/08-fine-tuning-lora
- Tool-call round trips per provider, security rules -> parts/p11-b.md ## phases/11-llm-engineering/09-function-calling
- Eval pipeline, sample-size table, CI wiring; cost/cache/rate-limit tiers; guardrail thresholds and tools -> parts/p11-b.md ## 10-evaluation / 11-caching-cost / 12-guardrails
- Service skeleton, failure table, A/B bucketing, scaling tiers -> parts/p11-c.md ## 11-llm-engineering/13-production-app
- MCP stateless revision (_meta, error codes, headers, MRTR) -> parts/p11-c.md ## 11-llm-engineering/14-model-context-protocol
- Provider cache table, break-even math, layout -> parts/p11-c.md ## 11-llm-engineering/15-prompt-caching
- LangGraph API/checkpointing/interrupts; framework decision tree -> parts/p11-c.md ## 16-langgraph-state-machines / 17-agent-framework-tradeoffs

### Flags (unverified or inconsistent in source)
- Accuracy/cost/correlation figures (CoT 10-40%, SC 56.5->74.4, LoRA vs full quality, judge 80-88%, cost breakdown $22,500->~$5.4k, defense 80/95/99%) are uncited lesson claims.
- Lost-in-middle numbers conflict (85-90 vs 60-70 vs "10-20% drop"); provider enforcement of minItems/maxItems unclear; 1h cache write premium stated as 2x in text/code but "50% over" in one step; Anthropic 25% write premium absent from the demo cost calculator.
- Demo code is mostly simulated (keyword judge, hash embeddings, regex guardrails, word-overlap rerank); chunk sizes in code are WORDS, recommendations are TOKENS.

---

## Phase 13: Tools and protocols
Scope: tool/function-calling and schema design, structured output, MCP (server/client/transport/security/auth/reliability/conformance), A2A, Agent Skills, observability, LLM routing. Refs [Lnn] = lesson nn in parts/p13-{a,b,c}.md. MCP details target revision `2026-07-28` as taught by the course; verify error codes/headers against the real spec before shipping.

### Decision rules
1. If a model must trigger an action -> native function calling with a bounded loop (5-20 turns; MAX_TURNS circuit breaker), not "prompt for JSON" (prompt-JSON fails ~5-15%; strict native reaches ~98-99%, lesson claims) [L01].
2. If a tool mutates state, spends money or touches user data -> mark `consequential` and gate (confirm/audit/scope); keep one turn to at most two of {untrusted input, sensitive data, consequential action} (Rule of Two) [L01, L15].
3. If you support >1 LLM provider -> one canonical Tool type + per-provider translators; OpenAI `arguments` is a JSON STRING, Anthropic `input` and Gemini `args` are objects; results: role `tool`+`tool_call_id` / `tool_result`+`tool_use_id` / `functionResponse.id` [L02].
4. If output must match a schema -> constrained decoding/strict (OpenAI `strict:true` needs all props in `required`, `additionalProperties:false`, no `$ref`; optional = `["string","null"]`); otherwise generate -> parse -> validate -> feed back path+message, max 3 retries (>3 = bad schema/prompt) [L02, L04].
5. If the model returns a `refusal` / no tool call under forced schema -> treat as a typed result, never retry [L04].
6. If tool calls are independent reads -> run in parallel (wall clock = max, not sum), keyed by call id; if ordered/dependent, rate-limited or mutating the same resource -> serialize (`parallel_tool_calls:false` / `disable_parallel_tool_use`) and cap concurrency [L03].
7. If streaming tool args -> one accumulator per call id; JSON.parse only on end-of-call event (OpenAI `finish_reason="tool_calls"`, Anthropic `content_block_stop`); never brace-count [L03].
8. If a tool has an `action` param with >3 values or a "do everything" shape -> split into atomic verb-noun snake_case tools (monolith is 15-30% worse, vendor claim); description `Use when ... Do not use for ...` 40-1024 chars; enum closed sets; `pattern` on ids; errors that teach with an example [L05].
9. If provider limits matter -> OpenAI 128 tools/depth 5/args <=8192 B; Anthropic 64 tools; Gemini 64 functions, OpenAPI subset (enum on object fields ignored; uppercase types) - vendor numbers, unverified; with large registries namespace (`notes_list`) [L02, L05].
10. If a capability is addressable content -> MCP resource (host/app picks, stable namespaced URI, `-32602` on bad URI); user-started workflow -> prompt; side effect -> tool. Never expose one operation as all three [L10].
11. If building any new MCP server/client -> stateless: stamp `params._meta` (protocolVersion + clientCapabilities [+ clientInfo]) on EVERY request, implement `server/discover`, return `resultType:"complete"`, serverInfo `_meta`, `ttlMs`+`cacheScope` (`public`|`private` only; secrets/user data `private`+`ttlMs:0`); sorted lists [L06-L07, L10].
12. If a server needs the client LLM / user input / roots -> do not send server requests; return `input_required` + `inputRequests` + sealed `requestState` (MRTR, only on tools/call, prompts/get, resources/read); new server default is calling a model provider directly (sampling/roots deprecated) [L11-L12].
13. If work outlives a request, needs restart recovery, cancel or later input -> Tasks extension (`io.modelcontextprotocol/tasks`): persist before returning `resultType:"task"`; implement only `tasks/get|update|cancel`; check tenant+principal on every call [L13].
14. If using HTTP transport -> single POST `/mcp`; mirrored `MCP-Protocol-Version`/`Mcp-Method`/`Mcp-Name` must equal body (`-32020`, HTTP 400) BEFORE version check (`-32022`); exact-match Origin allowlist (403); GET/DELETE 405; ignore `Mcp-Session-Id`/`Last-Event-ID`; notification -> 202 empty. stdio: JSON-RPC only on stdout, logs to stderr, exit on EOF [L09].
15. If a client meets a server of unknown era -> probe `server/discover`; recognized modern error (`-32020/-32021/-32022`) = stay modern; ambiguous (timeout, close, `-32601`) = fail closed unless that exact peer is allowlisted for one validated legacy `initialize` [L08, L31].
16. If remote MCP over HTTP -> OAuth profile: RFC 9728 PRM (path-preserving well-known) -> AS metadata must list PKCE `S256`; enrollment pre-registered > CIMD > DCR (deprecated); `resource` param, exact `iss` check (RFC 9207), token `aud` == canonical resource, tokens keyed `(issuer, resource)`, no token passthrough; 403 `insufficient_scope` step-up with new request id [L16, L18].
17. If admitting third-party servers/tools -> registry is an index, not approval: exact namespace segment match, provenance join, pin whole descriptor digest (name+description+schema+annotations) under qualified name; unknown/changed digest -> quarantine; rollback only to evidenced active pin [L15, L17, L30].
18. If choosing a skill vs other primitive -> repeatable multi-step judgment = skill; must-always-happen = hook/code; typed external capability = MCP tool; isolated context = subagent; repo rules = AGENTS.md; one-shot = prompt. Skill is context, never a permission boundary [L22, L26].

### Non-negotiable quality rules
- Validate every tool call's args against the schema server-side before executing (unless strict), and return results with the matching call id [L01, L02].
- Bound every loop: turn cap, MRTR rounds, tokens/bytes/spend, retries [L01, L11, L21].
- Tool descriptions, annotations (`readOnlyHint`, `destructiveHint`), `clientInfo`, `serverInfo`, resource text and prompt templates are untrusted data; annotations are never authorization [L05, L07, L15].
- Enforce authorization inside executors on every call/read/task method; capabilities are compatibility, not authorization [L07, L15].
- Anything the client echoes (`requestState`, task id, cursor) is untrusted: seal state (principal, method, SHA-256 args digest, expiry ~300 s, phase, nonce), HMAC or encrypt, re-authorize each retry [L11, L12, L15].
- Single-use confirmation nonces live in a store shared by all instances, claimed atomically with the mutation; `cancel` stays retryable, `decline` consumes, replay -> `-32602` [L12, L15].
- Errors: JSON-RPC error for undispatchable requests; `isError:true` complete result for tool-level failures; keep codes distinct (`-32602`, `-32020`, `-32021`, `-32022`, `-32601`) [L06, L28].
- Never put secrets/credentials through form elicitation, headers (`x-mcp-header` audit names only), logs or evidence bundles; redact recursively before hashing/logging [L12, L28, L31].
- Credentials per hop: inbound token never forwarded upstream; backend tokens bound to backend issuer+resource [L16, L17].
- Scope/path containment by normalized component compare (`commonpath`), re-checked before the mutation; never string-prefix [L12, L24].
- Mutations get a business `idempotencyKey` (key+args fingerprint+stored result, atomic and durable); a new JSON-RPC id is not dedup [L29].
- Content capture (prompts/completions) in traces OFF by default; propagate `traceparent` into MCP calls (stdio via `_meta`) [L20].
- Keep legacy (<= 2025-11-25) handshake/session code in an isolated, version-gated, allowlisted adapter; never one permissive validator [L06, L31].
- A green fixture/simulation run is not production evidence; mark unobserved things "unverified" [L23, L27].

### Build checklist
1. Classify each capability: tool vs resource vs prompt vs skill vs hook vs A2A delegation; mark pure vs consequential [L01, L10, L22].
2. Write tool schemas: snake_case verb-noun, "Use when / Do not use for", enums, patterns, closed objects (`additionalProperties:false`), `outputSchema` if structured; lint in CI (block/warn/nit) [L05, L28].
3. Define one canonical Tool type and per-provider translators; set tool_choice and parallel flags per tool class [L02, L03].
4. Implement the loop: decide -> validate -> gate -> execute -> observe with turn cap; handle refusal, parse error, schema violation [L01, L04].
5. For MCP server: central `complete()` wrapper, `server/discover`, deterministic sorted lists, per-method `ttlMs`/`cacheScope`, validation order (envelope -> `_meta` -> headers=body -> version -> capability -> authz) [L06, L07].
6. Choose transport: stdio for local child; Streamable HTTP for network (Origin, headers, 405, `subscriptions/listen` for change events with ack first) [L09, L10].
7. Add MRTR/tasks only where needed; seal state; durable store before returning handle; honor `pollIntervalMs` [L11-L13].
8. HTTP auth: PRM + AS metadata gate, CIMD/pre-registered enrollment, PKCE S256, `resource`, `iss` check; resource server checks `iss` allow-list before JWKS, `aud`, `exp`, scope; scheduled JWKS refresh + one re-fetch on unknown `kid` (never rotate); declare revocation window and fail-closed policy [L16, L18].
9. Gateway (if multi-server): namespacing, descriptor pins, admission records, per-request policy, principal-keyed rate limits, fresh `_meta` per backend hop, redacted audit [L17].
10. Reliability: per-transport cancel (stdio `notifications/cancelled`; HTTP close stream), idle + absolute timeouts, bounded progress queue, backoff with jitter (cap 8000 ms), reconnect = refetch, retry matrix safe/conditional/unsafe [L29].
11. Skills: directory with `SKILL.md` (name == dir, kebab-case <=64; description <=1024 = capability + trigger + negative boundary), body <500 lines, refs one hop deep, scripts argv-only; set invocation contract per actor; filter by eligibility BEFORE scoring [L22, L24, L25].
12. Observability: root `invoke_agent` span, children `llm.chat`(CLIENT), `tool.execute`(INTERNAL), `mcp.call`(CLIENT); `gen_ai.*` attrs; 3 metrics [L20].
13. Routing: aliases, ordered fallback with retry budget, PII redaction before send, per-key budgets, cost per provider/model/tokens [L21].
14. Build conformance corpus: golden + negative transcripts per era, SDK differential, proxy 3-view evidence [L31].

### Ship checklist
- Registry lint passes (no `block`), no duplicate tool names, injection regexes clean (`<system>`, `ignore previous`, shorteners) [L05, L15].
- Negative tests: unsupported version, missing `_meta`/capabilities, header/body mismatch, bad cursor, unknown tool, replayed nonce, tampered/expired state, wrong `aud`/`iss`, insufficient scope [L07, L15, L16, L31].
- Every consequential tool has gate + audit; Rule of Two reviewed; typed verbs not generic `run` [L15].
- Descriptor pins recorded; drift test quarantines; rollback target verified (version, digests, active status, health) before promotion [L30, L31].
- Concurrent same-key idempotency test, restart/reopen test, overload test preserving the final response, notification egress is 202 empty [L29, L31].
- Skill release gate: lint -> routing (precision/recall incl. near misses, held-out) -> baseline vs treatment -> scripts -> safety -> installed-tree manifest match; thresholds declared before results (code defaults 0.8/0.8/0.9; prose example 0.95/0.90) [L27].
- Traces show correct parentage at the collector (not just shared trace id); content capture off; health window needs samples >0 [L20, L23, L31].
- Sandbox enforced outside the skill (net none, read-only FS, cap-drop ALL, pids/mem limits); approvals show target+consequence [L26].
- Fallback chain tested with provider failure; cost attributed per request [L21].

### Top pitfalls
1. Unbounded tool/fallback/MRTR loops (cost blowup) [L01, L11, L21].
2. Retrying a timed-out mutation with a new request id (double execution) [L29].
3. Trusting unsigned `requestState`/cursors/task ids, or confirmation reused with different args [L11, L15].
4. Gateway authorizes header name while origin executes a different body (no header=body check, or prefix Origin match) [L09, L28].
5. Pinning a first-seen poisoned descriptor, or treating registry presence / display name / scanner pass as a security review [L15, L17, L30].
6. Downgrading to legacy after a recognized modern error, or one permissive validator for both eras [L08, L31].
7. Token mistakes: passthrough upstream, missing/wildcard `aud`, rotate-as-fallback on unknown `kid`, dropping path from well-known URL, shared cache for `private` results [L16, L18, L10].
8. Treating skill text or `allowed-tools` as a permission/sandbox, or high-impact skills left implicitly routable [L25, L26].
Also: parsing partial streamed JSON; retrying refusals; writing logs to MCP stdout [L03, L04, L07].

### Open the detail when
- Provider payload shapes, tool_choice mapping, limits, strict-schema form -> parts/p13-a.md ## 13-tools-and-protocols/02-function-calling-deep-dive
- Linter regexes/severities and description patterns -> parts/p13-a.md ## 13-tools-and-protocols/05-tool-schema-design
- MCP error ordering, TTL defaults, client probe/merge details, HTTP pipeline status codes -> parts/p13-a.md ## 06-mcp-fundamentals, 08-building-an-mcp-client, 09-mcp-transports
- MRTR, sealed state, elicitation modes, tasks, MCP Apps CSP -> parts/p13-b.md ## 11-mcp-sampling .. 14-mcp-apps
- OAuth/CIMD/JWKS/revocation failure table, gateway order and codes -> parts/p13-b.md ## 16-mcp-security-oauth-2-1, 17-mcp-gateways-and-registries, 18-mcp-auth-production
- A2A Agent Card, task states, `A2A-Version` header, parts -> parts/p13-b.md ## 19-a2a-protocol
- Skill frontmatter limits, catalog budgets, invocation matrix, sandbox flags, eval gate -> parts/p13-c.md ## 22, 24, 25, 26, 27
- Tool contracts (`x-mcp-header`, structuredContent, pagination), reliability, registry pins, conformance gate -> parts/p13-c.md ## 28, 29, 30, 31
- OTel span tree/attrs and routing gateway choices -> parts/p13-c.md ## 20-opentelemetry-genai, 21-llm-routing-layer

---

## P14 Agent engineering (loop, memory, runtimes, eval, security, workbench, product framing)
Refs are lesson numbers (14-agent-engineering/NN). Benchmark/vendor numbers are paper or vendor claims, not reproduced; flagged "unverified" where the notes flag them.

### Decision rules
1. If steps are predictable and auditable -> workflow (engineer owns graph): chain/route/parallel/orchestrator-workers/evaluator-optimizer; if open-ended or variable-length -> agent loop (model owns graph); start simplest, direct API calls before a framework (because framework layers hide prompts and control flow) [12, 01]
2. If you build any tool-using agent -> own the 5 parts first: message buffer, tool registry, stop condition, turn budget, observation formatter; cap turns (40-400 for long agents; 10-12 in toys) and keep the cap even with other stop paths (finish, no tool calls, max tokens, guardrail) [01]
3. If a tool errors (400, validation, timeout, unknown tool) -> return a structured error string as the observation, never crash and never let the agent infer success (because cascading failure and hallucinated success are the top killer) [01, 06, 26]
4. If a task is structured with known tools and token-sensitive -> ReWOO (planner DAG with #E refs, workers, solver; ~5x fewer tokens on HotpotQA, paper claim); if >30 steps on web/computer use -> Plan-and-Act; if short/unknown environment -> ReAct; validate DAG (acyclic, refs resolved, tools exist) before running [02]
5. If output is "almost right" and a verifier exists (tests, linter, calculator, search) -> CRITIC-style grounded refine; budget 1-3 passes; stop = verifier passes OR (model says fine AND iterations>=2) OR max_iter; use a structurally different evaluator prompt; with no external verifier do not pay latency for a stub [05, 03]
6. If you consider tree search (ToT/LATS/MCTS) -> only with a cheap, reliable programmatic value function (unit tests, target distance) and a token budget; cost is 100-1000x CoT; gate behind a complexity check; noisy LLM self-eval finds good-scoring wrong answers [04, 11]
7. If memory is needed -> choose by shape: 2-tier paging for >100k-token/multi-session (MemGPT); typed blocks + async sleep-time consolidation when memory ops hurt latency or facts go stale (Letta); hybrid vector+KV+graph with fused score 0.6 relevance/0.2 importance/0.2 recency (half-life 86400s default) for semantic+fact+relationship queries (Mem0); bigger context windows do not replace it [07, 08, 09]
8. If a capability repeats across sessions -> store it as a versioned skill (code + description), dedup on register, pin child versions, add tag filters once library passes a few hundred skills [10]
9. If runtime shape is unclear -> pick shape before framework: request-response only <30s; streaming for UX; any run >30s that cannot restart -> durable execution (checkpoint full state after every node: LangGraph / AutoGen actors); queue + DLQ for batch; cron for housekeeping; Agno/Mastra only if stack/perf fits and LLM latency doesn't dominate [29, 13, 14, 18]
10. If multi-agent seems attractive -> justify first; order: single agent+workflows -> supervisor (2-4 specialists) -> swarm (latency over clarity) -> hierarchical (only when supervisor context overflows) -> debate (accuracy over cost; start N=3,R=2, sparse star/ring for cost); always hop counter (refuse after ~3) [28, 25, 12]
11. If the agent reads anything external (web, PDF, DOM, tool output, memory) -> treat as untrusted data; only direct user messages are permission; add PVE (cheap validator checks each candidate tool call vs user intent, sensitive surface, injection-shaped args; one extra inference/call) + allowlist navigation + human confirm on money/data/login + memory-write guard [27, 21, 07]
12. If you pick CrewAI -> Flow first for production (deterministic, audit); Crew only where autonomy earns cost; Sequential before Hierarchical (manager LLM can ~triple tokens); backstory <200 words; use output_pydantic for handoffs; side-effecting tools in Flow steps [15, 28]
13. If you evaluate an agent -> three layers: public benchmarks for cross-model comparison only (SWE-bench Verified not raw; contamination: 32.67% leaked solutions in SWE-bench+), custom offline evals in CI (gate on regression, e.g. fail if pass rate drops >5 pts vs main), online monitoring; every guardrail/learned rule maps to an eval case; use state-based success checks and report step/cost P50/P75/P95 [19, 20, 30]
14. If the repo is the system of record -> build the 7-surface workbench (Instructions, State, Scope, Feedback, Verification, Review, Handoff); audit each 0-2, fix weakest first; minimum = short AGENTS.md router + agent_state.json + task_board.json [31, 32]
15. If you need "done" to be objective -> deterministic gate over real artifacts (acceptance cmds ran and exited 0, no null exit, no forbidden writes, coverage floor 0.80, drop >0.01 blocks); no LLM in the gate; reviewer rubric (5 dims x 0-2: pass >=7, <5 or any 0 = hard fail) runs after gate pass, read-only on the diff [38, 39, 37]
16. If a session is long or degrading -> generate handoff packet (summary, changed_files, commands_run, failed_attempts, open_risks, next_action, verdict_pointer), end session, resume fresh; wrap up at 50-75% context, not 95% [40]
17. If a build request arrives as an output ("build an X") -> outcome frame first (user, situation, current behavior, desired outcome, constraints, non-goals; no solution named), then real-workflow evidence, assumption map (risk = impact*uncertainty + irreversibility), smallest slice that covers the required proof set, spec, metrics, stage choice [47-53]
18. If stage is unclear -> no real users/data needed = prototype; consequence >=4, irreversible, or not operationally ready = pilot (owner, audit, rollback, exit criteria); production only when org accepts SLO/on-call/security/cost/rollback/monitoring/retirement [53]

### Non-negotiable quality rules
- Tool descriptions say when to use each tool; validate every call (type, enum, required, reject unknown fields); include a no-tool/refuse path [06]
- Parallel tool calls carry a tool_use_id correlator; results returned by id [01, 06]
- Success is verified against real state (re-probe, test exit code), never the agent's claim [26, 37, 38]
- Every loop, handoff, debate, retry and message queue has a hard cap (turns, hops, max_iter, max_messages=100 style) [01, 12, 14, 28]
- Tool-output/retrieved/memory text is data, tagged by source; memory writes and retrievals scanned for directive-shaped text [27, 07]
- Prefer narrow tools (git_status) over generic run_shell; declare per-tool read/write surface, network, timeout (and enforce it) [06]
- Checkpoint full state (tool state, memory writes), not just chat; record nondeterminism so resume works [13]
- Memory entries store session_id/turn_id/source; every block has limit+description; invalidate rather than delete conflicting facts [07, 08, 09]
- Telemetry: OTel GenAI spans (invoke_agent, tool, chat with parent links, gen_ai.provider.name); content by reference ID, never full prompts in spans; set stability opt-in env var; link prompt version to traces [23, 24]
- Redact secrets at write (after truncation), rotate logs at 1 MB; exit_code null (timeout/missing binary) must block loop advance [37]
- State/board JSON validated on load AND commit; atomic write (mkstemp same dir, fsync, os.replace); refuse unknown schema_version; idempotency log for side-effecting calls [34]
- Every rule has a check function, severity (block|warn|info), and expiry (~90 days); aspirational rules deleted; router stays short (<~50-80 lines) [33, 32]
- Scope contract uses globs: forbidden + allowed + acceptance + rollback; prefix-aware path overlap for delegation; one owner per path [36, 45]
- Every claim has a receipt (file:line, log, test); unsupported facts block the frame; thresholds fixed before results [43, 52]

### Build checklist
1. Pick control flow (workflow vs agent) by task shape; draw the graph and count steps [12]
2. Implement loop: 5 parts, error-string observations, turn cap, tool_use_id, full trace per run [01]
3. Define tools: schema, when-to-use descriptions, validation, timeouts, sandbox surface [06]
4. Add planning/reflection only where gated: ReWOO for structured, grounded refine with external verifier, search only with programmatic value [02-05]
5. Choose memory tier(s), eviction, consolidation/TTL, source refs, injection guard [07-09]
6. Choose runtime shape, then framework (Agents SDK, Claude Agent SDK, LangGraph, AutoGen/Agent Framework, CrewAI Flow, Agno/Mastra) by stack/state needs [13-18, 29]
7. Security: source-tag content, PVE validator, allowlists, human confirm on sensitive actions, per-step safety for computer use [21, 27]
8. Observability: OTel spans, platform (Langfuse all-in-one/prompt mgmt; Phoenix RAG/drift; Opik optimization/guardrails) benchmarked on your corpus [23, 24]
9. Workbench: AGENTS.md router, state, board, rules file with checks, init probes (<=3s each, halt on fail), scope contract, feedback runner, gate, reviewer, handoff [31-40]
10. Evals: 1 case per guardrail, CI regression gate, convert each production failure into a case, gold trajectories for top ~20 tasks [30, 20]
11. Product framing: outcome frame -> workflow evidence -> assumption map -> slice -> spec (locked/bounded/delegated) -> metrics -> stage [47-53]
12. Install feedback ratchet: signal -> earliest owning layer -> owner + verification + retirement date [46, 54]

### Ship checklist
- Trace exists for a full run; tool errors surface as observations; turn/hop/message caps tested [01, 28]
- Eval suite passes CI gate vs stored baseline; step-count and cost distributions reported (not only pass rate) [30, 19]
- Injection test: poisoned retrieved/memory/DOM content is refused and does not trigger tools; sensitive actions need human confirm [27, 21]
- Memory: eviction, consolidation, TTL, scope filter by user_id on every retrieval verified (scope mixing leaks) [09]
- Durable runs resume from last checkpoint; queue has DLQ and trace export [13, 29]
- Gate reports at one path (outputs/verification/<task_id>.json); merge protected on passed:true; overrides signed, human-only, logged [38]
- Handoff packet generated with non-empty next_action; working tree clean; old handoffs marked superseded [40]
- Spans carry no full prompts/PII; license of runtime/observability tool read [23, 18, 24]
- Metrics: outcome + guardrail (+ counter-metric) with source/window/threshold and pass/fail/ambiguous written before results [52]
- Stage is observable from system (config, access control, telemetry), not just a banner; rollback rehearsed for pilot [53]

### Top pitfalls
1. Agent hallucinates success on a 400/failed command and cascades; no state re-probe [01, 26]
2. Trusting retrieved/tool/memory text as instructions (trust-boundary collapse, memory poisoning re-ingested next session) [27, 07]
3. Using search/self-critique without a grounded verifier: rubber-stamp loops, wrong answer scored high [04, 05]
4. Picking topology/framework first: multi-agent without justification, swarm bouncing, over-conditional graphs, Crew-as-prod, manager-LLM token tax [28, 13, 15]
5. Memory rot/bloat: unbounded reflections, blocks over limit, no consolidation, no citations, flat KV with scope leaks [03, 07-09]
6. Long or conflicting AGENTS.md (ambiguous instructions: 48.8% -> 28% resolve rate cited), rules with no check, incident rules never retired [32, 33, 46]
7. Gate/state weaknesses: non-atomic writes, null exit treated as pass, agent deleting failing tests (no coverage check), override theater, builder reviewing own work [34, 37, 38, 39]
8. Building the output not the outcome: solution leakage, averaged workflows, reported claims treated as requirements, thresholds moved after results, prototype quietly gaining users/data/authority [47, 48, 52, 53]

### Open the detail when
- ReAct/ReWOO/Reflexion/search specifics, toy-vs-source gaps -> parts/p14-a.md ## 01-the-agent-loop .. ## 05-self-refine-and-critic
- Tool schema/BFCL V4 weights, validation rules -> parts/p14-a.md ## 06-tool-use-and-function-calling
- Memory design, fusion weights, Letta blocks, Voyager skills -> parts/p14-a.md ## 07-memory-virtual-context-memgpt .. ## 10-skill-libraries-voyager
- LangGraph/AutoGen/CrewAI/Agents SDK/Claude Agent SDK/Agno-Mastra details -> parts/p14-a.md ## 13-.. ## 15-; parts/p14-b.md ## 16-.. ## 18-
- Benchmarks, voice latency budget, OTel attributes, observability platforms -> parts/p14-b.md ## 19-.. ## 24-
- Failure taxonomies, PVE injection defense, orchestration, runtime shapes, CI eval gate -> parts/p14-b.md ## 26-.. ## 30-
- Workbench files, schemas, init probes, scope contract, feedback JSONL, gate/override signing, reviewer rubric, handoff, pack installer -> parts/p14-c.md ## 31-.. ## 42-
- Task frame, evidence plan, delegation isolation, correction ratchet, outcome/assumption/slice/spec/metrics/stage/ratchet -> parts/p14-d.md ## 43-.. ## 54-
