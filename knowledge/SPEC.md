# Knowledge distillation spec

Source: https://github.com/rohitg00/ai-engineering-from-scratch (MIT).
Local clone used for reading: see the path given in each agent prompt.

## Rules (no guessing)
1. Read each assigned lesson's `docs/en.md` IN FULL, line by line, with the Read tool (use offset/limit chunks for long files). Do not skim, do not rely on the title or on memory.
2. Read the lesson's main code files (`code/*`) when they carry the actual implementation/pattern. Skip assets, notebooks, quiz.json, outputs unless they hold unique content.
3. Every claim must come from the files you read. If the lesson does not say it, do not write it. If something is ambiguous, write "unclear in source".
4. Every lesson entry must cite source paths (relative to repo root, e.g. `phases/14-agent-engineering/01-the-agent-loop/docs/en.md`).
5. Optimise for a future engineer/AI that must BUILD apps: decisions, patterns, pitfalls, checklists, minimal code. Not a retelling of the lesson.
6. Keep each lesson entry <= ~35 lines. Preserve exact names, parameters, numbers, thresholds, API/field names, and rules that matter.

## Entry format (one per lesson, in lesson order)
```
## <phase>/<NN-lesson-slug>
Source: <paths>
**What it is:** 1-2 sentences.
**Core ideas / rules:** bullets (exact terms, numbers, thresholds).
**When to use / when not:** bullets.
**Build pattern:** minimal pseudocode or the key snippet (<= 20 lines) taken from the lesson code.
**Pitfalls / failure modes:** bullets.
**Checklist:** 3-7 actionable items.
**Unclear in source:** (omit if none)
```

## File header
Start the output file with a 5-10 line "Phase part digest": the main takeaways of this batch and how its lessons relate. Then the entries.
