# Skill Token Footprint Reduction — Low-Level Design

> Revision 2, after uncle-lead and uncle-senior review (2026-09-14). See Key Decisions for what changed and why.

## Architecture

### The three layers

| Layer | Content | Loaded | Rule after this change |
|---|---|---|---|
| 1 | `name` + `description` frontmatter of every skill, command, agent | Every turn | Description states what the skill does and its "Use when" triggers in 120 to 350 characters; no workflow summary |
| 2 | `SKILL.md` body | On invocation | Procedure only: steps, gates, decision rules, bash the agent runs, output contract, Overview, Common Rationalizations, Red Flags, Verification. Target 250 lines, 350 ceiling for exempt skills |
| 3 | `skills/<name>/references/<topic>.md` and existing sidecars | When a Layer 2 pointer's trigger fires | Examples, templates, catalogs, per-tool tables, long checklists, mode-specific procedure branches. Each file is reached by at least one pointer that names its trigger |

Pointer form, from `docs/originals/skill-anatomy.md:116-124`: one line, at the position the content occupied, stating the situation and the file. Inside a skill: "When writing the first test for a module, read `references/testing-patterns.md`." From a command: the same sentence with the path written as `${CLAUDE_PLUGIN_ROOT}/skills/<name>/references/<file>`, the form `scripts/gen-goose-recipes.sh:31-33` rewrites for Goose and `scripts/build-codex-surfaces.py:22-28` resolves for Codex. Overrides do not affect command-side pointers; an override that wants different reference content ships its own file and points at it from its own body.

### Work packages, in execution order

**WP-A Agents and tiers.** Highest per-session effect, smallest edit.
- `agents/uncle-dev-ag-graph-analyst.md:137-163`, `agents/uncle-dev-ag-repo-research-analyst.md:246-272`, `agents/uncle-dev-ag-review-synthesizer.md:87-113`: Example Invocation uses `subagent_type: "uncle-dev:<frontmatter-name>"` for Claude Code, followed by one host line: Codex native agent `uncle-dev-ag-<name>` (registered by file stem, `build-codex-surfaces.py:36-38,128`), Goose recipe `<name>` (`gen-goose-recipes.sh:15`), OpenCode agent `<name>` (`install-opencode.sh:110`), and "include the file body" only where no named agent exists.
- `skills/uncle-dev-code-review-and-quality/SKILL.md:257-268,287-288` adopts the same convention instead of bare `code-reviewer`.
- `model:` frontmatter is added only where the tier table (`skills/uncle-dev-subagent-model-routing/SKILL.md:20-29`) yields `haiku` or `sonnet`: `uncle-dev-ag-review-synthesizer` sonnet, `uncle-dev-ag-test-engineer` sonnet, `uncle-dev-ag-security-auditor` sonnet. `uncle-dev-ag-code-reviewer`, `uncle-lead`, `uncle-po` do synthesis and stay unpinned.
- One sentence per spawn site in: brownfield skill `:26-36` and command `:37-144` (agents 1, 2, 5 haiku; 3, 4 sonnet), code-review `:296-338` (reviewers inherit, synthesizer sonnet), learning-capture `:79-124` (Context Analyzer and Related Docs Finder haiku, Solution Extractor sonnet, Historian sonnet), learning-maintenance `:144`, feature-discovery `:29-38`, over-engineering-audit `:76-83`, initiative-map `:51`, `commands/uncle-dev-review.md:57-67`. Scouts go to sonnet rather than haiku when graphify is OFF, per `codebase-research:92`. Write-safety rule at `subagent-model-routing:44-50` is restated once per site.
- `learning-capture:85,95`: orchestrator reads `solution-schema.yaml` once and passes the relevant fields into both agent prompts.

**WP-B Hygiene.**
- `hermes.md` and `TEMPLATES.md` move to `docs/originals/`; `scripts/lib/manifest.sh:38` `ASSET_RULES` is unchanged.
- `AGENT_RULES.md` sections 2 and 4 are rewritten to name only agents in `agents/` and scripts in `scripts/`; sections 1, 3, 5, 6 unchanged.
- `plugins/uncle-dev/.codex-plugin/plugin.json` `skills` path points at a directory that exists, or the manifest drops the key; `.agents/plugins/marketplace.json:11-14` remains valid.
- The local `scanner/__pycache__/` is already untracked and ignored; delete locally, no repo change.
- `skills/uncle-dev-code-context/` is deleted after removing it from `.claude-plugin/marketplace.json:24`, `.agents/plugins/marketplace.json:25`, `README.md:198`, `CLAUDE.md:32`, and confirming `grep -rn uncle-dev-code-context commands/ agents/ hooks/ scripts/` is empty apart from generated lists. The stale loader calls in `plugins/uncle-dev/commands/uncle-dev-build.md:54,104` and `uncle-dev-plan.md:43,116` disappear when `sync-plugin.sh` regenerates the copy after WP-E edits `commands/`.

**WP-C Deduplication onto existing scripts.**
- SDD-mode bash block in `decision-acknowledgment:8-13`, `learning-capture:31-36`, `planning-and-task-breakdown:13-18`, `shipping-and-launch:13-18` becomes the `uncle-dev-detect-mode.sh` call from `spec-driven-development:19-23`. This is a deliberate behaviour improvement when config is absent: the inline block returns empty, the script autodetects and falls back to `lid-ears` (`uncle-dev-detect-mode.sh:50-80`), matching `task-selection:87-91`. `<!-- UNCLE_DEV:BRANCH:* -->` markers stay in place.
- Graphify availability check in `codebase-research:28`, `debug-error:28`, `planning-and-task-breakdown:99`, `ubiquitous-language:40` becomes one line pointing to `uncle-dev-graphify-aware-analysis:16`.
- Python snippets at `debug-error:126-135` and `planning-and-task-breakdown:151-161` are removed; pointers at `:141` and `:167` remain.
- Cross-skill pairs from research section A are diffed; the owning skill keeps the content, the other keeps a two-line pointer plus any one-line rule specific to it. Owners: spec-traceability for `@spec`, browser-testing-with-devtools for DevTools, frontend-ui-engineering for accessibility, business-observability for monitoring, changelog-generation for changelog format, security-and-hardening for boundaries.

**WP-D Extraction: pilot, then top six, then mode splits.**
1. Pilot on `uncle-dev-test-driven-development`: move `:147-231`, `:232-358` (merge into `testing-patterns.md`), `:359-389` (pointer to browser-testing), `:440-468` (pointer to spec-traceability). Then run a task that requires the moved content (write the first test for a module with a fixture) and record in the research document whether the agent opened `references/testing-patterns.md` when the trigger fired. If it did not, stop WP-D and test the routing-table form used at `business-observability/SKILL.md:78-85` before touching any other skill.
2. If the pilot holds, extract `code-review-and-quality` (`:11-87` criteria detail to `references/five-axis-criteria.md`, axes stay as headings; `:250-350` to `references/parallel-orchestration.md`, read in full mode only; `:224-249`, `:351-368`, `:399-457`, `:484-495`), `setup-local` (`:232-399` to `references/install-claude.md`, `install-codex.md`, `install-opencode.md`, read per detected tool; `:252-353` embedded `hooks.json` becomes "read `hooks/hooks.json`" and `scripts/tests/hook-block-drift.test.sh` asserts the pointer and that the file parses), `api-and-interface-design` (`:11-281`), `frontend-ui-engineering` (`:9-89`, `:105-153`, `:154-224` merge into `accessibility-checklist.md`, `:225-277`), `planning-and-task-breakdown` (`:28-74`, `:191-241`, `:268-340` templates to `references/templates.md`).
3. Mode-gated splits, which are correctness wins independent of size: `task-selection` Path A `:95-165` and Path B `:169-312` to `references/resolution-lid-ears.md` and `references/resolution-openspec.md`, read by the mode from `:77-81`, with the four `UNCLE_DEV:BRANCH` markers kept around the pointer lines so `mode-branch-split.test.sh:24-31,56-70` passes; `context-engineering` `:177-254` to `references/recover-session.md`, read when Route picks Mode C.
4. The remaining 15 oversized skills are not touched. The recipe (tag sections, move, pointer at position, lint, read the pointer) is recorded here for later passes.

**WP-E Targeted command, description, and hook fixes.**
- `commands/uncle-dev-build.md:50-55,100-105`, `uncle-dev-plan.md:41-46,95-99`, `uncle-dev-ship.md:37-42,71-76`: load each skill once before the mode branch.
- `commands/uncle-dev-brownfield.md:37-144`: five agent prompts move to `skills/uncle-dev-brownfield-reverse-engineering/references/agent-prompts.md`; command and skill point there with the plugin-root path form.
- Where a command has a `## Working Principles` block today (19 files), reduce to the four labels with one sentence each; do not add the block to the 12 that lack it; `uncle-dev-proactive-memory` keeps its hook-driven body.
- The 18 descriptions over 350 characters are rewritten to 120 to 350. Before rewriting, a script extracts every quoted string and every clause after "Use when", "Trigger", "Triggers on", "when the user says" into a checklist; the rewrite must contain each.
- `hooks/destructive-command-guard.sh:44-70`: `split_segments` normalizes the chain operators (semicolon, and, or, pipe, command substitution, backtick) with bash parameter expansion (bash 3.2 compatible), no `python3`. The allowlist stays per-segment after the split. New test in `scripts/tests/hook-contract.test.sh`: an allowlisted head such as `cat x` followed by a recursive-delete tail still blocks; one case per operator.
- `hooks/spec-coherence-guard.sh:180-189`: delete the second scanner call at `:186` and reuse `$report`. The `|| true` capture at `:180-181` that keeps `rc` at zero is left as is; making the gate live is a separate decision.
- `hooks/check-agents-md.sh:90-114`: the stale-path grep runs only inside the OVERSIZED branch. No cache, no writes.
- Size check: eight lines inside `scripts/lint-skills.sh`, placed before the `npx`/`jq` guards at `:44-45`, accepting the same path arguments so `hooks/pre-commit-guard.sh:89-91` can pass staged files. Limit 250, or 350 for names in a `case` list of at most five skills (initially `uncle-dev-setup-local`). Report-only until the nori-lint backlog is also gated; `--enforce` applies to both together.

**Installer completeness (crosses WP-D).** `scripts/lib/instruction-adapter.sh:18-22` and `scripts/install-plugin.sh:250-253` copy only `SKILL.md` for `test-driven-development`, `incremental-implementation`, `code-review-and-quality` to Copilot, Cline, Kiro, Pi; `install-plugin.sh:289-297` gives Cursor three bare `SKILL.md` rule files. Before WP-D step 2, both copy the whole skill directory, and Cursor co-locates `references/` next to the rule file. A new test asserts every `references/` path named in an installed SKILL.md resolves for each target.

## Constraints

- Moved content stays inside its own skill directory so `.claude-plugin/marketplace.json` skill paths, installer copies, and user overrides keep working.
- Claude Code, Codex, OpenCode, Goose installers copy skill directories whole. Adapter hosts and Cursor do not today; that changes in this initiative before extraction touches an adapter skill.
- `SKILL.md` frontmatter remains `name` and `description` only, plus `user-invocable` where present. Description max stays 1,024 characters per skill-anatomy; this change targets 350.
- Hook registrations in `hooks/hooks.json`, emitted JSON shapes, exit codes, and message texts do not change. The commit-gate exit-status defect is out of scope.
- `uncle-dev-load-skill.sh`, `uncle-dev-config.sh`, `uncle-dev-detect-mode.sh`, `sync-plugin.sh`, `check-manifest.sh` are not modified.
- No file under `skills/` reads `.agents/uncle-dev-setup.yaml` directly.
- Line count is `wc -l` on the committed file.

## Key Decisions

- **Sequence by tokens paid, not tokens on disk.** Fan-out and pasted agent bodies cost more per session than any skill body; WP-A goes first. Rejected: the original order that put agents last.
- **Pilot before broad extraction.** The pointer mechanism is assumed, not demonstrated; the benchmark cannot detect an agent ignoring a pointer. One skill, one observed run, then six. Rejected: extracting all 23 at once (23 files of conflict surface on an unverified mechanism).
- **250 target, 350 ceiling, `case` list not a file.** Report-only needs no exemptions; when enforcing, at most five names fit a `case`. Promote to a file at the sixth. Rejected: a standalone check script and exemption file for a check that is eight lines.
- **No whole-line allowlist short-circuit in the destructive guard.** The allowlist is prefix-glob per segment; applied to the unsplit command, an allowlisted head chained to a destructive tail would pass. Removing Python from the splitter already removes the interpreter start, so the short-circuit had nothing left to save.
- **Leave `plugins/uncle-dev/commands/` alone.** It is generated by `sync-plugin.sh`, enforced by `check-manifest.sh:191-194,258`, read by `setup-noninteractive.test.sh:185`, and costs zero context. Rejected: gitignoring it (breaks a fresh-clone `run-all.sh`) and deleting it (touches three scripts and a test for no token gain).
- **Do not make the spec-coherence commit gate live inside this change.** It is a behaviour users have never seen; turning it on belongs in its own decision with its own test. Only the dead duplicate scanner call goes.
- **No mtime cache in `check-agents-md.sh`.** Stale-path answers change when referenced files move, not when AGENTS.md changes, and Case 1 runs in every repo so a cache would write into non-uncle-dev projects. Gating the grep behind OVERSIZED is one `if`.
- **No 100-line minimum for new reference files.** The repo already has 18 below it and the mode splits are 70 to 77 lines. Rejected as a gate during migration; revisit as hygiene later.
- **Description ceiling 350, 18 rewrites.** Consistent with the token target and with routing precision; a description that summarizes workflow degrades routing regardless of length.
- **Keep the four Working Principles labels where the block exists.** Users without the global CLAUDE.md keep the frame; commands without the block do not gain it.
- **Pin `model:` only where the table says haiku or sonnet.** Synthesis agents inherit by the table's own rule.

## Rollback

Each work package is its own commit series. Pointers and reference files are added and removed together, so reverting a package restores the previous layout. The size check is report-only throughout, so no partial state breaks CI. WP-D step 1 has an explicit stop condition.

## Out of Scope

- Rewriting any skill's prose for tone or clarity.
- Extraction on the 15 oversized skills outside the pilot, top six, and mode splits; the recipe above applies when a later pass picks them up.
- Enforcing the size check before the nori-lint backlog is also enforced.
- Making the spec-coherence commit gate live; changing `plugins/uncle-dev/` packaging.
- Measuring trigger accuracy beyond the existing benchmark and the pilot observation.
