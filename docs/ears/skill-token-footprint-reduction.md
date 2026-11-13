# Skill Token Footprint Reduction — EARS Specifications

> Revision 2, after uncle-lead and uncle-senior review (2026-09-14). Units renumbered to execution order. Removed: whole-line allowlist short-circuit, plugin-copy change, mtime cache, 100-line reference floor, standalone size script and exemption file, "add model: to every agent". Added: pilot gate, installer completeness, host-specific agent naming, branch-marker preservation, explicit no-op for the dead commit gate.

Baseline (tiktoken o200k, 2026-09-13): skill descriptions 3,462 tokens; 23 SKILL.md over 250 lines totalling 80,471 tokens with 31,353 in non-procedural sections; commands 28,100; agents 11,204. The pre-change nori-lint violation count is recorded at the start of work as the baseline for R-6.4.

## Unit 1: Agents and model tiers

**Why:** Fan-out is the largest per-session cost. Three agents are pasted whole into every spawn prompt and nine of eleven spawn sites state no tier, so the routing skill's cheaper tiers never take effect.

| ID | EARS statement |
| --- | --- |
| R-1.1 | THE SYSTEM SHALL change the Example Invocation in `uncle-dev-ag-graph-analyst`, `uncle-dev-ag-repo-research-analyst`, and `uncle-dev-ag-review-synthesizer` to `subagent_type: "uncle-dev:<frontmatter-name>"` for Claude Code, followed by one line naming the Codex native agent `uncle-dev-ag-<name>`, the Goose recipe `<name>`, the OpenCode agent `<name>`, and stating that the file body is included only where no named agent exists. |
| R-1.2 | THE SYSTEM SHALL use the same naming convention at the spawn sites in `uncle-dev-code-review-and-quality/SKILL.md` that currently name bare `code-reviewer` and `review-synthesizer`. |
| R-1.3 | THE SYSTEM SHALL add `model: sonnet` to `uncle-dev-ag-review-synthesizer`, `uncle-dev-ag-test-engineer`, and `uncle-dev-ag-security-auditor`, and SHALL NOT add a `model:` field to `uncle-dev-ag-code-reviewer`, `uncle-lead`, or `uncle-po`. |
| R-1.4 | WHERE a skill or command instructs spawning a subagent, THE SYSTEM SHALL state the model tier for that spawn in one sentence at the spawn site, using the tiers named in the LLD for brownfield, code-review, learning-capture, learning-maintenance, feature-discovery, over-engineering-audit, initiative-map, and `commands/uncle-dev-review.md`. |
| R-1.5 | IF graphify is OFF, THE SYSTEM SHALL route inline scouts to sonnet rather than haiku at every site that adopts R-1.4, matching `uncle-dev-codebase-research`. |
| R-1.6 | WHILE a spawned subagent runs on a tier below the orchestrator, THE SYSTEM SHALL keep it read-only per the write-safety rule in `uncle-dev-subagent-model-routing`, with the existing repro-test exception, and each R-1.4 sentence SHALL say so. |
| R-1.7 | WHEN `uncle-dev-learning-capture` dispatches its parallel agents, THE SYSTEM SHALL instruct the orchestrator to read `solution-schema.yaml` once and include the relevant fields in each agent prompt. |

## Unit 2: Repository hygiene

**Why:** Files that nothing loads ship in every install and mislead readers about what is authoritative.

| ID | EARS statement |
| --- | --- |
| R-2.1 | THE SYSTEM SHALL move `hermes.md` and `TEMPLATES.md` under `docs/originals/` and SHALL leave `ASSET_RULES` in `scripts/lib/manifest.sh` unchanged. |
| R-2.2 | THE SYSTEM SHALL rewrite `AGENT_RULES.md` sections 2 and 4 so every agent and script they name exists in this repository, and SHALL keep sections 1, 3, 5, and 6 unchanged. |
| R-2.3 | THE SYSTEM SHALL make the `skills` entry in `plugins/uncle-dev/.codex-plugin/plugin.json` reference a directory that exists, or remove the entry, and SHALL keep `.agents/plugins/marketplace.json` valid. |
| R-2.4 | THE SYSTEM SHALL remove `skills/uncle-dev-code-context/` together with its entries in `.claude-plugin/marketplace.json`, `.agents/plugins/marketplace.json`, `README.md`, and `CLAUDE.md`, IF `grep -rn uncle-dev-code-context commands/ agents/ hooks/ scripts/` returns nothing outside generated lists. |
| R-2.5 | THE SYSTEM SHALL NOT change `plugins/uncle-dev/commands/`, `scripts/sync-plugin.sh`, or `scripts/check-manifest.sh` other than regenerating the copy after command edits. |

## Unit 3: Deduplication onto existing scripts

**Why:** The same bash, Python, and guidance appear in several skills; each copy drifts and is paid on load. Every replacement targets a script or skill that already exists.

| ID | EARS statement |
| --- | --- |
| R-3.1 | WHERE a `SKILL.md` reads `preferences.sdd_mode` through an inline `uncle-dev-config.sh` block, THE SYSTEM SHALL replace the block with the `uncle-dev-detect-mode.sh` call used by `uncle-dev-spec-driven-development`. WHEN no config file exists the value changes from empty to the script's autodetected result; this is intended. |
| R-3.2 | WHEN R-3.1 edits a skill containing `<!-- UNCLE_DEV:BRANCH:* -->` markers, THE SYSTEM SHALL keep all marker pairs and `scripts/tests/mode-branch-split.test.sh` SHALL pass. |
| R-3.3 | WHERE a `SKILL.md` other than `uncle-dev-graphify-aware-analysis` carries the graphify availability bash check, THE SYSTEM SHALL replace it with a one-line instruction to run the check defined in that skill. |
| R-3.4 | THE SYSTEM SHALL remove the Python hyperedge snippets from `uncle-dev-debug-error` and `uncle-dev-planning-and-task-breakdown`, leaving the existing pointers. |
| R-3.5 | WHERE two skills carry the same guidance, THE SYSTEM SHALL keep it in the owning skill named in the LLD and replace the other occurrence with a pointer of at most two lines plus any one-line rule specific to that skill. |
| R-3.6 | THE SYSTEM SHALL NOT change any numbered step, gate, or Verification item of the affected skills other than the replacements in R-3.1 to R-3.5. |

## Unit 4: Extraction, piloted then applied to the six largest

**Why:** 31,353 tokens of the oversized bodies are non-procedural, but whether agents follow a pointer at the original position has not been observed. One skill proves the mechanism before six more depend on it.

| ID | EARS statement |
| --- | --- |
| R-4.1 | THE SYSTEM SHALL first extract `uncle-dev-test-driven-development` alone, per the ranges in the LLD, merging test-pattern content into the existing `testing-patterns.md`. |
| R-4.2 | WHEN the pilot extraction is complete, THE SYSTEM SHALL run a task that requires the moved content and record in the research document whether the agent read the referenced file when the trigger fired. |
| R-4.3 | IF the pilot shows the agent did not read the referenced file, THE SYSTEM SHALL NOT extract any further skill until an alternative pointer form has been tested and recorded. |
| R-4.4 | IF the pilot passes, THE SYSTEM SHALL extract `uncle-dev-code-review-and-quality`, `uncle-dev-setup-local`, `uncle-dev-api-and-interface-design`, `uncle-dev-frontend-ui-engineering`, and `uncle-dev-planning-and-task-breakdown` per the LLD ranges, and SHALL NOT extract any other skill in this change. |
| R-4.5 | WHEN a section is moved, THE SYSTEM SHALL replace it at the same position with one pointer line naming the situation in which to read the file and the file path, and SHALL NOT move sections tagged PROCESS or BOILERPLATE. |
| R-4.6 | THE SYSTEM SHALL NOT contain, in any `SKILL.md`, a pointer of the form "see references/" or "see the reference files" without a stated trigger. |
| R-4.7 | THE SYSTEM SHALL keep every Overview, Common Rationalizations, Red Flags, and Verification section inline in its `SKILL.md`. |
| R-4.8 | WHEN `uncle-dev-task-selection` is invoked, THE SYSTEM SHALL instruct reading only the resolution reference matching the mode from `uncle-dev-detect-mode.sh`, with the four `UNCLE_DEV:BRANCH` markers retained around the pointer lines. |
| R-4.9 | WHEN `uncle-dev-code-review-and-quality` runs in quick mode, THE SYSTEM SHALL NOT require `references/parallel-orchestration.md`; in full mode it SHALL instruct reading it before dispatch. |
| R-4.10 | WHEN `uncle-dev-setup-local` detects the active tools, THE SYSTEM SHALL instruct reading only the `references/install-<tool>.md` files for tools detected. |
| R-4.11 | THE SYSTEM SHALL replace the embedded `hooks/hooks.json` copy in `uncle-dev-setup-local/SKILL.md` with an instruction to read `hooks/hooks.json`, and `scripts/tests/hook-block-drift.test.sh` SHALL assert that pointer and that the file parses. |
| R-4.12 | WHEN `uncle-dev-context-engineering` routes to Mode C, THE SYSTEM SHALL instruct reading `references/recover-session.md`; Modes A and B SHALL NOT require it. |
| R-4.13 | WHEN `scripts/install-plugin.sh` installs an adapter skill for Copilot, Cline, Kiro, or Pi, or a Cursor rule, THE SYSTEM SHALL copy the skill's `references/` directory alongside `SKILL.md`, and a test SHALL assert every `references/` path named in an installed SKILL.md resolves for each target. R-4.13 SHALL land before R-4.4 touches any adapter skill. |
| R-4.14 | WHEN Unit 4 is complete, THE SYSTEM SHALL measure the six extracted bodies at or below half their pre-change combined tokens (baseline: TDD 4,733; code-review 4,886; setup-local 6,550; api-design 2,801; frontend-ui 2,446; planning 3,519). |

## Unit 5: Commands, descriptions, hooks

**Why:** Each of these is a small, verifiable defect: skills loaded twice, one command longer than its skill, descriptions that summarize workflow and degrade routing, a Python subprocess per Bash call, a scanner run twice.

| ID | EARS statement |
| --- | --- |
| R-5.1 | THE SYSTEM SHALL load each skill once, before any SDD-mode branch, in `commands/uncle-dev-build.md`, `uncle-dev-plan.md`, and `uncle-dev-ship.md`. |
| R-5.2 | THE SYSTEM SHALL move the five agent prompts in `commands/uncle-dev-brownfield.md` to `skills/uncle-dev-brownfield-reverse-engineering/references/agent-prompts.md`, referenced from the command with the `${CLAUDE_PLUGIN_ROOT}/skills/...` path form and from the skill with a relative path. |
| R-5.3 | WHERE a command has a `## Working Principles` block today, THE SYSTEM SHALL reduce it to the four labels with one sentence each; THE SYSTEM SHALL NOT add the block to commands that lack it, and `uncle-dev-proactive-memory` keeps its existing body. |
| R-5.4 | THE SYSTEM SHALL keep every command's frontmatter, `$ARGUMENTS` handling, mode routing, and hard-gate wording unchanged. |
| R-5.5 | THE SYSTEM SHALL rewrite each skill description longer than 350 characters (18 today) to between 120 and 350 characters, third person, stating what the skill does followed by its triggers, without summarizing workflow steps. |
| R-5.6 | WHEN a description is rewritten, THE SYSTEM SHALL preserve every trigger phrase of the original, where a trigger phrase is any quoted string or any clause introduced by "Use when", "Trigger", "Triggers on", or "when the user says", checked against an extracted list. |
| R-5.7 | WHEN all descriptions are rewritten, THE SYSTEM SHALL measure the description slice at or below 2,770 tokens. |
| R-5.8 | THE SYSTEM SHALL normalize chained commands in `hooks/destructive-command-guard.sh` without spawning `python3`, SHALL keep the allowlist check per segment after splitting, and SHALL block the same set of commands as before. |
| R-5.9 | THE SYSTEM SHALL add to `scripts/tests/hook-contract.test.sh` one case per chain operator (semicolon, and, or, pipe, command substitution, backtick) asserting that an allowlisted head followed by a destructive tail still blocks. |
| R-5.10 | WHEN `hooks/spec-coherence-guard.sh` handles a `git commit`, THE SYSTEM SHALL invoke `scan-spec-coherence.py` at most once, reusing its output for the report; THE SYSTEM SHALL NOT change the exit-status capture that currently keeps the block path inactive. |
| R-5.11 | WHEN `hooks/check-agents-md.sh` evaluates an existing AGENTS.md, THE SYSTEM SHALL run the stale-path scan only when the OVERSIZED condition is met, and SHALL NOT write any cache file. |
| R-5.12 | THE SYSTEM SHALL NOT change any hook's registration in `hooks/hooks.json`, emitted JSON shape, exit codes, or advisory and block message text. |

## Unit 6: Size rule and non-regression

**Why:** The written budget is 500 lines and nothing checks it. The rule becomes checkable inside the tool that already lints skills, and the change is acceptable only if every existing check still passes.

| ID | EARS statement |
| --- | --- |
| R-6.1 | THE SYSTEM SHALL state in `docs/originals/skill-anatomy.md`, `docs/improved/reference/skill-anatomy.md`, and CLAUDE.md Conventions that every `SKILL.md` targets 250 lines, with a 350-line ceiling for orchestration-heavy skills named in the lint script. |
| R-6.2 | WHEN `scripts/lint-skills.sh` runs, THE SYSTEM SHALL, before its `npx` and `jq` availability guards, print one line per `SKILL.md` over 250 lines (or over 350 for names in its exemption `case`, initially `uncle-dev-setup-local`, at most five names) giving file, count, and limit, accepting the same path arguments as the rest of the script. |
| R-6.3 | WHILE nori-lint runs report-only, THE SYSTEM SHALL keep the size check report-only; WHEN `--enforce` is passed, both SHALL gate together. |
| R-6.4 | WHEN any work package lands, THE SYSTEM SHALL pass `bash scripts/lint-skills.sh` with no violation count above the recorded baseline and no size violation outside the exemption list. |
| R-6.5 | WHEN any work package lands, THE SYSTEM SHALL pass `scripts/tests/run-all.sh`, including `check-manifest.sh`, `hook-contract.test.sh`, `hook-toggles.test.sh`, `hook-block-drift.test.sh`, `mode-branch-split.test.sh`, `installer-safety.test.sh`, and `skill-loader.test.sh`. |
| R-6.6 | WHEN the final work package lands, THE SYSTEM SHALL produce the benchmark table with 3/3 PASS on the uncle-dev arm and SHALL append a re-run of the token measurement from research section F to the research document. |
| R-6.7 | THE SYSTEM SHALL keep `uncle-dev-load-skill.sh`, `uncle-dev-config.sh`, `uncle-dev-detect-mode.sh`, `sync-plugin.sh`, `check-manifest.sh`, and the setup YAML schema byte-identical to their pre-change state. |
