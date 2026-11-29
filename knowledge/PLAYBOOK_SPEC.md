# Playbook section spec
Goal: the CORE of the distilled notes, for an engineer/AI that must BUILD high-quality LLM/agent apps fast. Not a summary of lessons.
Input: the verified part files named in your prompt (read them fully). Use only what they say; where a note says "unverified" or "unclear in source", keep that flag.
Output: one markdown section, <= 140 lines, in this structure:
1. `### Decision rules` - 10-18 rules of the form "If <situation> -> <choice> (because <reason>) [lesson ref]". Include the thresholds/numbers that matter.
2. `### Non-negotiable quality rules` - 8-14 rules that apply to every build in this area, each one line, with [lesson ref].
3. `### Build checklist` - ordered checklist to design/build.
4. `### Ship checklist` - checks before release.
5. `### Top pitfalls` - the 8 costliest mistakes.
6. `### Open the detail when` - 5-8 lines: "<situation> -> parts/<file>.md ## <lesson>".
Be specific (names, numbers, codes), no filler. Do not git commit.
