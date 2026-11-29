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

