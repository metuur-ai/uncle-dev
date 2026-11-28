# Skill Token Footprint Reduction — Tasks

Source of truth: `docs/ears/skill-token-footprint-reduction.md` (revision 2). Stories are grouped by EARS unit and ordered by execution priority from the LLD: agents and tiers first, then hygiene, dedup, piloted extraction, targeted fixes, and the size rule last so it reports on a finished tree. Each unit is independently shippable. Story 0.1 records the baselines every later `verify:` compares against.

Conventions from the touched `AGENTS.md` files apply: new tests are `scripts/tests/<unit>.test.sh` with `PASS:`/`FAIL:` lines and are wired into `run-all.sh` only by the story that owns that wiring; `scripts/lib/manifest.sh` stays the single inventory; no script or story reads `.agents/uncle-dev-setup.yaml` directly.

---

## Unit 0: Baselines

- [ ] 0.1 Record pre-change baselines (est: ~15m)
  - why: Units 4, 5, and 6 compare against "the pre-change count"; without a recorded number those checks cannot fail.
  - acceptance: R-6.4, R-6.6 — the nori-lint violation count, the tiktoken measurement from research section F, and a `run-all.sh` pass are recorded before any edit.
  - verify: `.devlocal/research/2026-09-13-token-footprint-skills-commands-agents-rules.md` gains a section G with the lint count, the token table, and the `run-all.sh` result; `git status` shows only that file changed.
  - landed:

## Unit 1: Agents and model tiers

- [ ] 1.1 Named agent types in the three Example Invocations (deps: 0.1, est: ~30m)
  - why: Three agents ask to be pasted whole into every spawn prompt, paying 4 to 8 KB per spawn on top of the definition.
  - acceptance: R-1.1 — Example Invocation uses `subagent_type: "uncle-dev:<frontmatter-name>"` for Claude Code, plus one host line for Codex, Goose, OpenCode, and body-inclusion only where no named agent exists.
  - verify: `grep -n "Include this entire agent file" agents/` returns nothing; each of the three files names the four host forms; `scripts/build-codex-surfaces.py` and `gen-goose-recipes.sh` still run clean.
  - landed:

- [ ] 1.2 Same naming convention in code-review spawn sites (deps: 1.1, est: ~15m)
  - why: The review skill spawns bare `code-reviewer` and `review-synthesizer`, a third naming form.
  - acceptance: R-1.2 — spawn sites in `skills/uncle-dev-code-review-and-quality/SKILL.md` use the R-1.1 convention.
  - verify: `grep -n "code-reviewer\|review-synthesizer" skills/uncle-dev-code-review-and-quality/SKILL.md` shows only `uncle-dev:` or `uncle-dev-ag-` prefixed forms.
  - landed:

- [ ] 1.3 Pin `model: sonnet` on the three bounded agents only (deps: 0.1, est: ~10m)
  - why: The tier table pins bounded work and leaves synthesis on inherit; pinning everything would contradict it.
  - acceptance: R-1.3 — `model: sonnet` added to review-synthesizer, test-engineer, security-auditor; no `model:` on code-reviewer, uncle-lead, uncle-po.
  - verify: `grep -l "^model:" agents/*.md` lists exactly uncle-senior, graph-analyst, repo-research-analyst, review-synthesizer, test-engineer, security-auditor.
  - landed:

- [ ] 1.4 Tier sentence at every spawn site (deps: 1.1, est: ~45m)
  - why: Nine of eleven spawn sites state no tier, so the routing skill's cheaper tiers never take effect.
  - acceptance: R-1.4, R-1.5, R-1.6 — one sentence per spawn site in brownfield (skill and command), code-review, learning-capture, learning-maintenance, feature-discovery, over-engineering-audit, initiative-map, `commands/uncle-dev-review.md`, naming the LLD tier, the graphify-OFF sonnet rule, and the read-only rule.
  - verify: a grep for `haiku\|sonnet\|inherit` in each of the nine files hits at every spawn site listed in LLD WP-A; each hit's sentence mentions read-only.
  - landed:

- [ ] 1.5 Learning-capture reads `solution-schema.yaml` once (deps: 1.4, est: ~10m)
  - why: Two parallel agents each read the same schema file today.
  - acceptance: R-1.7 — the orchestrator reads the schema once and passes fields into both agent prompts.
  - verify: `skills/uncle-dev-learning-capture/SKILL.md` names `solution-schema.yaml` in the orchestrator step and not in the Context Analyzer or Solution Extractor prompts.
  - landed:

## Unit 2: Repository hygiene

- [ ] 2.1 Move `hermes.md` and `TEMPLATES.md` under `docs/originals/` (deps: 0.1, est: ~10m)
  - why: 35K tokens of files nothing loads sit at repo root next to the files that are authoritative.
  - acceptance: R-2.1 — both files moved; `ASSET_RULES` in `scripts/lib/manifest.sh` unchanged.
  - verify: `git diff --stat` shows two renames and no change to `scripts/lib/manifest.sh`; `bash scripts/check-manifest.sh` passes.
  - landed:

- [ ] 2.2 Rewrite `AGENT_RULES.md` sections 2 and 4 (deps: 0.1, est: ~30m)
  - why: The file ships to every install and routes to agents and scripts that do not exist here.
  - acceptance: R-2.2 — every agent and script named in sections 2 and 4 exists in `agents/` or `scripts/`; sections 1, 3, 5, 6 byte-unchanged.
  - verify: a script lists every backticked name in sections 2 and 4 and confirms a matching file; `git diff` touches no line outside those two sections.
  - landed:

- [ ] 2.3 Fix the Codex plugin manifest `skills` path (deps: 0.1, est: ~10m)
  - why: `plugins/uncle-dev/.codex-plugin/plugin.json` points at a directory that does not exist.
  - acceptance: R-2.3 — the `skills` entry references an existing directory or is removed; `.agents/plugins/marketplace.json` stays valid.
  - verify: `jq -r .skills plugins/uncle-dev/.codex-plugin/plugin.json` resolves to an existing path or is null; `bash scripts/check-manifest.sh` passes.
  - landed:

- [ ] 2.4 Remove the `uncle-dev-code-context` tombstone skill (deps: 0.1, est: ~20m, mutex: inventory)
  - why: A 27-line skill that says "converted to rule" still costs its description every turn.
  - acceptance: R-2.4 — skill directory removed with its entries in both marketplace files, README, and CLAUDE.md, only if the reference grep is empty outside generated lists.
  - verify: `grep -rn uncle-dev-code-context commands/ agents/ hooks/ scripts/` is empty; `bash scripts/check-manifest.sh` and `scripts/tests/run-all.sh` pass; `commands/uncle-dev-build.md` and `uncle-dev-plan.md` no longer load it (see 5.1).
  - landed:

## Unit 3: Deduplication onto existing scripts

- [ ] 3.1 Replace inline SDD-mode blocks with `uncle-dev-detect-mode.sh` (deps: 0.1, est: ~20m)
  - why: Four skills carry an identical six-line config read that a shared script already performs, with better fallback.
  - acceptance: R-3.1, R-3.2 — decision-acknowledgment, learning-capture, planning-and-task-breakdown, shipping-and-launch call the detect-mode script; all `UNCLE_DEV:BRANCH` marker pairs retained.
  - verify: `grep -l "preferences.sdd_mode" skills/*/SKILL.md` returns nothing; `bash scripts/tests/mode-branch-split.test.sh` passes.
  - landed:

- [ ] 3.2 Replace copied graphify checks and Python snippets with pointers (deps: 0.1, est: ~20m)
  - why: The availability check and two Python snippets are copied from `uncle-dev-graphify-aware-analysis`, which the same files already point to.
  - acceptance: R-3.3, R-3.4 — graphify bash check remains only in graphify-aware-analysis; hyperedge snippets removed from debug-error and planning-and-task-breakdown.
  - verify: `grep -l "graphify-out/graph.json \] && echo" skills/*/SKILL.md` lists only graphify-aware-analysis; `grep -c "json.load(open('graphify-out" skills/uncle-dev-debug-error/SKILL.md skills/uncle-dev-planning-and-task-breakdown/SKILL.md` is 0 for both.
  - landed:

- [ ] 3.3 Cross-skill duplicates: keep the owner, point from the other (deps: 0.1, est: ~60m, mutex: tdd-skill)
  - why: Six topics live in two skills each and drift independently.
  - acceptance: R-3.5, R-3.6 — for `@spec`, DevTools, accessibility, monitoring, changelog format, and security boundaries, the owning skill keeps the content and the other keeps a pointer of at most two lines plus any skill-specific one-liner; no step, gate, or Verification item changes otherwise.
  - verify: a diff of each removed block against the owner is recorded in `.devlocal/<user>/3.3/scratchpad.md` with the one-liners kept; `bash scripts/lint-skills.sh` count is at or below the 0.1 baseline.
  - landed:

## Unit 4: Extraction, piloted then applied to the six largest

- [ ] 4.1 Installers copy `references/` for adapter hosts and Cursor (deps: 0.1, est: ~45m)
  - why: Five hosts receive only `SKILL.md` for three skills in the move list; pointers would dangle there.
  - acceptance: R-4.13 — `install-plugin.sh` and `lib/instruction-adapter.sh` copy each adapter skill's `references/` alongside `SKILL.md`; Cursor co-locates them next to the rule file.
  - verify: new `scripts/tests/references-resolve.test.sh` installs to a `mktemp -d` target per host and asserts every `references/` path named in an installed SKILL.md exists; test passes; wired into `run-all.sh` in this story.
  - landed:

- [ ] 4.2 Pilot extraction on test-driven-development (deps: 3.3, 4.1, est: ~45m, mutex: tdd-skill)
  - why: The pointer mechanism is assumed, not observed; one skill proves it before six more depend on it.
  - acceptance: R-4.1, R-4.5, R-4.6, R-4.7 — LLD ranges moved, test-pattern content merged into `testing-patterns.md`, each replaced at position by a one-line triggered pointer; Overview, Common Rationalizations, Red Flags, Verification stay inline.
  - verify: `wc -l skills/uncle-dev-test-driven-development/SKILL.md` is at or under 250; `grep -n "see references" skills/uncle-dev-test-driven-development/SKILL.md` is empty; lint count at or below baseline.
  - landed:

- [ ] 4.3 Observe the pilot and record the result (deps: 4.2, est: ~30m)
  - why: This is the stop condition for the rest of Unit 4.
  - acceptance: R-4.2, R-4.3 — a task requiring the moved content is run and the research document records whether the agent read `references/testing-patterns.md` when the trigger fired; if not, no further extraction until an alternative pointer form is tested and recorded.
  - verify: research document section H exists with the task prompt, the observed tool calls, and a PASS or STOP line; stories 4.4 to 4.7 remain unstarted if STOP.
  - landed:

- [ ] 4.4 Extract code-review-and-quality and api-and-interface-design (deps: 4.3, est: ~60m)
  - why: Second and fourth largest movable blocks; code-review also gains a mode-gated orchestration reference.
  - acceptance: R-4.4, R-4.5, R-4.6, R-4.9 — LLD ranges moved to `references/five-axis-criteria.md`, `references/parallel-orchestration.md`, and api-design references; quick mode does not require the orchestration file, full mode instructs reading it before dispatch.
  - verify: both `SKILL.md` at or under 250 lines; the quick-mode path text has no reference to `parallel-orchestration.md`; lint at or below baseline.
  - landed:

- [ ] 4.5 Extract setup-local with per-tool install references (deps: 4.3, est: ~60m)
  - why: Largest body by tokens and on the exemption list; per-tool content is only needed for detected tools.
  - acceptance: R-4.4, R-4.10, R-4.11 — `:232-399` split into `references/install-claude.md`, `install-codex.md`, `install-opencode.md` read per detected tool; the embedded `hooks.json` copy replaced by "read `hooks/hooks.json`".
  - verify: `wc -l` at or under 350; `scripts/tests/hook-block-drift.test.sh` updated to assert the pointer and that `hooks/hooks.json` parses, and passes; `bash scripts/tests/setup-noninteractive.test.sh` passes.
  - landed:

- [ ] 4.6 Extract frontend-ui-engineering and planning-and-task-breakdown (deps: 4.3, est: ~45m)
  - why: Fifth and sixth largest movable blocks; frontend merges into an existing accessibility checklist, planning gains a templates file that 5.2 also points to.
  - acceptance: R-4.4, R-4.5, R-4.6 — LLD ranges moved; accessibility content merged into `accessibility-checklist.md`; planning templates in `references/templates.md`.
  - verify: both `SKILL.md` at or under 250 lines; no bare "see references"; lint at or below baseline.
  - landed:

- [ ] 4.7 Mode-gated splits for task-selection and context-engineering (deps: 4.3, est: ~45m)
  - why: Both branches load today regardless of mode; splitting by mode is a correctness win independent of size.
  - acceptance: R-4.8, R-4.12 — task-selection Path A and B in `references/resolution-lid-ears.md` and `resolution-openspec.md`, read by detected mode, four `UNCLE_DEV:BRANCH` markers kept around the pointer lines; context-engineering Mode C in `references/recover-session.md`, read only when Route picks Mode C.
  - verify: `bash scripts/tests/mode-branch-split.test.sh` passes; task-selection at or under 250 lines, context-engineering at or under 250; the Mode A and B text does not reference `recover-session.md`.
  - landed:

- [ ] 4.8 Measure the six extracted bodies (deps: 4.4, 4.5, 4.6, est: ~10m)
  - why: The unit's numeric acceptance.
  - acceptance: R-4.14 — combined tokens of the six bodies at or below half the recorded baseline.
  - verify: re-run the section F script; result appended to the research document; sum ≤ 12,467.
  - landed:

## Unit 5: Commands, descriptions, hooks

- [ ] 5.1 Load each skill once in build, plan, ship (deps: 2.4, est: ~20m)
  - why: Three commands load the same skills once per SDD path.
  - acceptance: R-5.1, R-5.4 — one loader block per skill, placed before the mode branch; frontmatter, `$ARGUMENTS`, routing, and gate wording unchanged.
  - verify: `grep -c uncle-dev-load-skill.sh` per file equals the number of distinct skills loaded; `bash scripts/tests/skill-loader.test.sh` passes; `bash scripts/sync-plugin.sh && bash scripts/check-manifest.sh` passes.
  - landed:

- [ ] 5.2 Move brownfield agent prompts into the skill's references (deps: 1.4, est: ~30m)
  - why: The command is 204 lines against an 87-line skill because the five prompts live only in the command.
  - acceptance: R-5.2 — prompts in `skills/uncle-dev-brownfield-reverse-engineering/references/agent-prompts.md`; command points with the `${CLAUDE_PLUGIN_ROOT}/skills/...` form, skill with a relative path.
  - verify: `commands/uncle-dev-brownfield.md` under 100 lines; `bash scripts/gen-goose-recipes.sh` output resolves the rewritten path; sync-plugin and check-manifest pass.
  - landed:

- [ ] 5.3 Reduce existing Working Principles blocks to four labels plus one sentence (deps: 0.1, est: ~30m)
  - why: 2,610 tokens of per-command prose that repeats a frame the four labels already carry.
  - acceptance: R-5.3, R-5.4 — in the 19 commands that have the block, four labels with one sentence each; not added to the 12 without it; `uncle-dev-proactive-memory` unchanged.
  - verify: `grep -l "^## Working Principles" commands/*.md | wc -l` is still 19; each block is at most 5 lines; sync-plugin and check-manifest pass.
  - landed:

- [ ] 5.4 Rewrite the 18 descriptions over 350 characters (deps: 0.1, est: ~60m)
  - why: Long descriptions summarize workflow and degrade routing, and they load every turn.
  - acceptance: R-5.5, R-5.6, R-5.7 — each between 120 and 350 characters, third person, what-then-triggers, every original trigger phrase preserved against an extracted checklist; description slice at or below 2,770 tokens.
  - verify: the trigger-phrase extraction script output is committed to `.devlocal/<user>/5.4/scratchpad.md` with each phrase ticked; the section F script reports ≤ 2,770; `bash scripts/lint-skills.sh` at or below baseline.
  - landed:

- [ ] 5.5 Destructive guard splits chains without Python (deps: 0.1, est: ~45m, mutex: hook-tests)
  - why: One interpreter start per Bash call in every repo, for a split that bash parameter expansion can do.
  - acceptance: R-5.8, R-5.9, R-5.12 — no `python3` in the guard; allowlist still per segment after splitting; same block set; one new test per chain operator asserting an allowlisted head with a destructive tail still blocks; registration, JSON shape, exit codes, messages unchanged.
  - verify: `grep -c python3 hooks/destructive-command-guard.sh` is 0; `bash scripts/tests/hook-contract.test.sh` passes including the six new cases; `bash scripts/tests/hook-toggles.test.sh` passes.
  - landed:

- [ ] 5.6 Spec-coherence guard runs the scanner once (deps: 0.1, est: ~15m, mutex: hook-tests)
  - why: On a failing commit the scanner runs twice; the second call's output is the only thing used.
  - acceptance: R-5.10, R-5.12 — at most one scanner invocation per commit, output reused; the exit-status capture is left as is.
  - verify: `grep -c "scan-spec-coherence.py" hooks/spec-coherence-guard.sh` is 1 in the commit branch; hook tests pass; `git diff` does not touch the `|| true` line.
  - landed:

- [ ] 5.7 Stale-path scan only in the OVERSIZED branch (deps: 0.1, est: ~15m, mutex: hook-tests)
  - why: Every edit where an AGENTS.md exists runs a stale-path grep whose answer is only reported alongside the oversize warning.
  - acceptance: R-5.11, R-5.12 — `find_stale_paths` runs only when the OVERSIZED condition is met; no cache file written; messages unchanged.
  - verify: hook tests pass; editing a file under a 20-line AGENTS.md with a dead path yields the plain advisory; under a 61-line AGENTS.md yields OVERSIZED plus STALE.
  - landed:

## Unit 6: Size rule and non-regression

- [ ] 6.1 State the 250 target in skill-anatomy and CLAUDE.md (deps: 0.1, est: ~15m)
  - why: The written budget is 500 lines; the rule has to exist before a check can report against it.
  - acceptance: R-6.1 — both skill-anatomy copies and CLAUDE.md Conventions say 250 target, 350 ceiling for exempt orchestration-heavy skills named in the lint script.
  - verify: `grep -n "250" docs/originals/skill-anatomy.md docs/improved/reference/skill-anatomy.md CLAUDE.md` hits in all three; `grep -n "500 lines" ` in the same files is empty.
  - landed:

- [ ] 6.2 Size check inside `lint-skills.sh`, report-only (deps: 6.1, est: ~30m)
  - why: Eight lines in the existing lint script give the rule teeth without a new script or dependency.
  - acceptance: R-6.2, R-6.3 — before the `npx`/`jq` guards, prints one line per SKILL.md over its limit (250, or 350 for the `case` list starting with setup-local, at most five names), accepts the same path arguments, gates only under `--enforce` together with nori-lint.
  - verify: `bash scripts/lint-skills.sh` on the current tree lists the oversize files without a Node install present (guards come after); `bash scripts/lint-skills.sh skills/uncle-dev-setup-local` reports against 350; `hooks/pre-commit-guard.sh` picks it up on a staged SKILL.md.
  - landed:

- [ ] 6.3 Final non-regression and re-measurement (deps: 1.5, 2.4, 3.3, 4.8, 4.7, 5.4, 5.7, 6.2, est: ~30m)
  - why: The change is acceptable only if every existing check passes and the numbers moved.
  - acceptance: R-6.4, R-6.5, R-6.6, R-6.7 — lint at or below baseline with zero size violations outside exemptions; `run-all.sh` green; benchmark 3/3 PASS on the uncle-dev arm; token table re-run appended to the research document; the five untouched scripts and the schema byte-identical to 0.1.
  - verify: `bash scripts/tests/run-all.sh` exits 0; benchmark report shows 3/3; `shasum` of `uncle-dev-load-skill.sh`, `uncle-dev-config.sh`, `uncle-dev-detect-mode.sh`, `sync-plugin.sh`, `check-manifest.sh`, `uncle-dev-setup.schema.json` matches the values recorded in 0.1.
  - landed:
