# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

Practices adopted from getsentry/skills (Apache-2.0), rewritten to uncle-dev's format. No new skills; each lands as a reference file or a section of an existing skill.

- **`scripts/scan-skill.py`** — static security scan for a skill directory: instruction overrides, hidden characters, load-time commands, frontmatter hooks, agent-config writes, secrets, escaping symlinks, risky script commands. Wired into the validation loop of `uncle-dev-custom-skill-authoring` and into the `lint-skills` workflow, where it gates on critical findings. Reviewed false positives live in `scripts/scan-skill.baseline`.
- **Confidence before severity** — `uncle-dev-security-and-hardening` gains a "Reporting Findings" section (trace attacker-controlled input before reporting, a do-not-flag list, list what was not verified). `uncle-dev-ag-security-auditor` and the Security axis of `uncle-dev-code-review-and-quality` point to it.
- **Review coverage** — the review checklist in `uncle-dev-code-review-and-quality` now records files read in full and areas not verified before the verdict.
- **`references/pr-description.md`** (under `uncle-dev-git-workflow-and-versioning`) — reviewer-facing PR titles and bodies sized to the change.
- **`references/pr-iteration-loop.md`** (under `uncle-dev-ci-cd-and-automation`) — drive a pull request to green with `gh`: sort feedback, read CI state, fix, verify, push, with explicit exit conditions.
- **`references/workflow-security-review.md`** (under `uncle-dev-ci-cd-and-automation`) — eight checks for GitHub Actions workflows, run whenever a workflow is created or changed.
- **`references/security-model.md`** (under `uncle-dev-security-and-hardening`) — read and write a per-repo `SECURITY_MODEL.md` (exposure, trust boundaries, invariants, reportable finding classes).
- **Settings audit** — `uncle-dev-setup-local` gains Step 7 (Claude Code only), backed by `references/settings-audit.md`: detect the stack, frameworks, and services, then propose a read-only `permissions.allow` list (baseline commands, detected tools only, uncle-dev skills, documentation domains) and MCP suggestions. Nothing is written without approval. `/uncle-dev-setup permissions` runs the audit on its own.
- **Reader Test** — `uncle-dev-design-architecture-docs` tests an HLD/LLD on a context-free reader; `uncle-dev-spec-driven-development` runs it before the hard gate.
- **`benchmarks/triggers/`** — trigger-collision eval for skill descriptions that compete for the same requests (duck vs uncle-senior, simplification vs over-engineering audit, idea-refine vs grill vs spec).
- **`docs/originals/skill-anatomy.md`** — routing-table convention for skills with three or more references, and an optional `SPEC.md` for skills that ship scripts or hooks.
- **`skills/AGENTS.md`** — context node for the skills tree.
- **`uncle-dev-ag-critic`** — adversarial reviewer pinned to `fable` and limited to read-only tools. It assumes the change is broken and reports one `severity | path:line | how it fails` line per issue. It runs as the fourth lens of Full-mode `/uncle-dev-review`, and the review synthesizer merges its findings.
- **Critic commit gate** — a new `SubagentStop` hook (`hooks/critic-verdict.sh`) records the critic's verdict against the exact uncommitted changes. In the strict profile, `pre-commit-guard` blocks a commit unless that verdict is a pass. Anything the hook cannot read counts as a failure.
- **Subagent model check** — the `/uncle-dev-setup` settings audit warns on `CLAUDE_CODE_SUBAGENT_MODEL=haiku`, the `..._FORCE` override, and an advisor ranked below the main model. After approval, it can add a `sonnet` fallback to `settings.local.json`.

### Changed

- **Explicit subagent models** — every plugin agent now sets `model:`, with `inherit` for the six that had none. Every inline spawn in the skills now passes a model alias. A user's `CLAUDE_CODE_SUBAGENT_MODEL` no longer moves reviewers, synthesis, or design work to a cheaper model.
- **Strict profile** — commits made through Claude Code with uncommitted changes now require a passing critic verdict. Use `/uncle-dev-mode balanced` to opt out for the session.
- **Learning replacement** — in `uncle-dev-learning-maintenance`, the replacement subagent returns a draft as text and the orchestrator writes the file.

## [2.0.0] - 2026-09-13

### Changed

**BREAKING — 12 skills renamed to remove command/skill name collisions.**

A plugin command and a plugin skill sharing a name both register under the same
`/` namespace, so each of these appeared twice in the command picker. The
`/uncle-dev-*` command names are unchanged; only the underlying skill names moved,
following the existing descriptive convention (`/uncle-dev-spec` →
`uncle-dev-spec-driven-development`).

| Command (unchanged) | Old skill name | New skill name |
|---|---|---|
| `/uncle-dev-acknowledge` | `uncle-dev-acknowledge` | `uncle-dev-decision-acknowledgment` |
| `/uncle-dev-brownfield` | `uncle-dev-brownfield` | `uncle-dev-brownfield-reverse-engineering` |
| `/uncle-dev-changelog` | `uncle-dev-changelog` | `uncle-dev-changelog-generation` |
| `/uncle-dev-custom-me` | `uncle-dev-custom-me` | `uncle-dev-custom-skill-authoring` |
| `/uncle-dev-feature-map` | `uncle-dev-feature-map` | `uncle-dev-feature-discovery` |
| `/uncle-dev-knowledge-capture` | `uncle-dev-knowledge-capture` | `uncle-dev-learning-capture` |
| `/uncle-dev-knowledge-maintenance` | `uncle-dev-knowledge-maintenance` | `uncle-dev-learning-maintenance` |
| `/uncle-dev-next-task` | `uncle-dev-next-task` | `uncle-dev-task-selection` |
| `/uncle-dev-pre-mortem` | `uncle-dev-pre-mortem` | `uncle-dev-pre-mortem-analysis` |
| `/uncle-dev-research` | `uncle-dev-research` | `uncle-dev-codebase-research` |
| `/uncle-dev-spec-annotations` `/uncle-dev-spec-graph` `/uncle-dev-spec-scan` | `uncle-dev-spec-annotations` | `uncle-dev-spec-traceability` |
| `/uncle-dev-wrap` | `uncle-dev-wrap` | `uncle-dev-session-handoff` |

**Migration.** `skills.overrides` and `skills.companions` in
`.agents/uncle-dev-setup.yaml` are keyed by skill name. If you override or extend
any skill in the table above, rename the key to the new name — an override on a
stale key is silently ignored. Anything referring to skills only through
`/uncle-dev-*` commands needs no change.

### Fixed

- `.agents/plugins/marketplace.json` listed a nonexistent `uncle-dev-setup` skill;
  corrected to `uncle-dev-setup-local`.

## [1.6.2] - 2026-08-31

## [1.6.1] - 2026-08-30

## [1.6.0] - 2026-08-30

_Work since `045f983` (2026-06-02): new Define/Brownfield/Review/Ship skills, a phased "ponytail patterns" adoption (drift guard, config tiers, debt markers, session modes, instruction adapters, benchmark harness), plus documentation skills and fixes._

### Added

**New skills**

- **`uncle-dev-grill`** — builds a shared design concept by relentlessly interviewing the user (depth-first design-tree walk, no fixed question cap) and synthesizing the answers into a PRD that feeds `uncle-dev-spec`. (Define)
- **`uncle-dev-ubiquitous-language`** — builds and maintains a DDD-style domain glossary (`docs/ubiquitous-language.md`) via codebase-scan or conversation mode, flagging ambiguities and synonyms; loaded as context during spec and planning. (Define)
- **`uncle-dev-verbalized-sampling`** — generates diverse edge cases for richer spec and test coverage. (Define)
- **`uncle-dev-brownfield`** — reverse-engineers LLD + EARS specs from a `/uncle-dev-feature-map` output via a 5-agent swarm: maps domains to segments, writes specs, drafts LLDs, and anchors `@spec` annotations. (Brownfield)
- **`uncle-dev-over-engineering-audit`** — finds removable bloat; one line per finding tagged exactly one of `delete|stdlib|native|yagni|shrink`, ranked biggest-cut-first, ending `net: -N lines, -M deps possible`. Diff and whole-repo scopes (whole-repo reuses the existing parallel-orchestration + review-synthesizer agent). (Review)
- **`uncle-dev-pre-mortem`** — imagines a plan has already failed and works backward to surface hidden risks before a launch or major decision. (Review)
- **`uncle-dev-speech`** — refines human-facing prose, with phrase, structure, and example references. (Ship)
- **`uncle-dev-changelog`** — generates user-facing changelogs from git history, translating technical commits into clear user-visible outcomes, with tone and example references. (Ship)

**New commands & capabilities**

- **`/uncle-dev-debt`** + the `// @debt <ceiling>, <upgrade>` marker convention (documented in `uncle-dev-spec-annotations`, both fields mandatory) — `harvest-debt.py` gathers markers into a ledger with location/ceiling/upgrade, flags malformed markers as silent-rot risk and sorts them to the top, and exits non-zero on rot risk.
- **`/uncle-dev-overkill-detector [review|audit|debt]`** — single command surfacing all over-engineering scopes: `review` runs the `uncle-dev-over-engineering-audit` skill against the diff for a tagged cut-list, `audit` runs the whole-repo scope (parallel fan-out + `uncle-dev-ag-review-synthesizer`), and `debt` harvests `@debt` markers into the ledger. A thin dispatcher over existing engines — no new orchestration.
- **`/uncle-dev-mode <strict|balanced|fast>`** — session-switchable strictness via a `UserPromptSubmit` hook that writes a session flag (`.uncle-dev/session-mode`, never mutates the YAML); `uncle-dev-config.sh` gains a session-flag tier for `execution_profile` (env → session flag → YAML → default). Rendered as `[UNCLE-DEV:<PROFILE>]` in the statusline without hijacking an existing one (Claude Code only).
- **`/uncle-dev-pro`** — session behavioral mode that has the agent operate as a senior collaborator, enforcing eight working habits for the rest of the session (act don't overplan, lead with the outcome, ground every claim, stop only at real boundaries, assess don't act uninvited, match effort to task, use the reason not just the request, keep lessons and check your own work) plus a one-paragraph "pocket version" fallback. Pure prompt-injection command — no hooks or scripts.
- **Full-coverage instruction adapters** — installer now emits per-tool instruction files: GitHub Copilot (`.github/copilot-instructions.md`), Cline (`.clinerules/`), Kiro (`.kiro/steering/`), and Pi (`.pi/rules/`), each writing the always-on AGENTS.md-derived rule plus curated on-demand skill copies. `check-manifest.sh --adapters <dir>` drift-guards generated adapters so hand-edits fail.
- **Benchmark harness** (`benchmarks/`) — promptfoo-based no-skill vs uncle-dev arms (same pinned model at temp 0) over three tasks (spec-first feature, interface-preserving refactor, review catch-rate with a planted off-by-one bug and an orphaned `@spec` id), with an offline grader and a byte-stable reproducible Markdown report.
- **Drift guard** (`scripts/check-manifest.sh`) — asserts marketplace/manifest skill + agent counts, README skill/command counts, and the plugin command set against the canonical roots minus an allowlist; wired into the test suite and install verify.
- **Env-var config override tier** — `uncle-dev-config.sh` resolves `UNCLE_DEV_<KEY>` env overrides above YAML and defaults, without mutating config.
- **Opt-in install-time skill-branch split** — `UNCLE_DEV_SPLIT_SKILLS=1` drops the inactive `sdd_mode` branch from dual-branch skills at install time (default ships verbatim).
- **nori-lint integration** for linting `SKILL.md` files.
- **Documentation skills** (`.claude/skills/`) — `docs-style`, `howto-docs`, `reference-docs`, `tutorial-docs`, `explanation-docs`, `review-ai-writing`, plus drafting/improvement helpers (`draft-docs`, `ensure-docs`, `improve-doc`, `humanize-beagle`).
- Expanded reference docs — Golden Circle model, FAQ & Troubleshooting, Learning Paths, tool-integration guides, and a prompts-by-skill reference.

**Earlier Unreleased work (from `045f983`)**

- **`request-refactor-plan` reference** (under `uncle-dev-dev-code-simplification`) — interviews the user and breaks a large refactor into a tiny-commit plan.
- **`design-an-interface` reference** (under `uncle-dev-dev-code-simplification`) — "Design It Twice": generates and compares radically different interface shapes by module depth.
- **Module Depth** section in `uncle-dev-api-and-interface-design` — deep vs shallow modules, with an AI-navigability rationale, rationalizations, a red flag, and a verification item.

### Changed

- **Command location** — commands moved from `.claude/commands/` to `commands/` (the `.claude/` prefix is dropped); install scripts and tests updated to match.
- **README** rewritten as accurate uncle-dev documentation.
- **Docs** — task and requirement definitions gained explicit "why" sections for clarity; skill descriptions refreshed across many skills.
- **`uncle-dev-dev-code-simplification`** — added an "Escalating Beyond Inline Simplification" section that routes interface-shape problems to `design-an-interface` (design phase) and too-large refactors to `request-refactor-plan` (build phase).
- **Glossary integration** — `uncle-dev-spec-driven-development` and `uncle-dev-planning-and-task-breakdown` now load the ubiquitous-language glossary and flag off-glossary terms.
- **Cross-phase wiring** — `design-architecture-docs` points to `design-an-interface` for uncertain module boundaries; `incremental-implementation` and `planning-and-task-breakdown` point to `request-refactor-plan` for large refactors.
- **Framing** — named "software entropy" in `dev-code-simplification`; added gray-box risk-tiering (strategic architect / tactical programmer) to `design-architecture-docs`; `idea-refine` now hands off to `grill`.
- **Code review** — added a module-depth check to the Architecture axis of `uncle-dev-code-review-and-quality`.
- **`uncle-senior`** — adopts ponytail's conscious-deferral discipline: the Challenge verdict gains a `DEFERRED:` field that ties off every scope cut with a **ceiling** (the condition that forces revisiting) and an **upgrade path**, so "later" doesn't become "never"; cuts persisting in code route to `// @debt <ceiling>, <upgrade>` (harvestable via `/uncle-dev-overkill-detector debt`); the cut-vocabulary (`yagni`/`stdlib`/`native`) and Duck-mode "what would make you need it later?" question reinforce it. Cross-links `uncle-dev-over-engineering-audit` and `uncle-dev-spec-annotations`.
- **Registration** — new skills and commands added to both marketplace manifests, the relevant phases in `CLAUDE.md`, and `scripts/setup-project.sh`; drift guard kept green throughout.
- **BREAKING — skill renamed** — `uncle-dev-setup` is now `uncle-dev-setup-local`, naming it for what it does: configure the local project, as distinct from the global uncle-dev installation. **The `/uncle-dev-setup` command name is unchanged**, so nothing changes for anyone invoking it that way. There is deliberately no alias for the old skill name. **Migration:** any project keying `skills.overrides` or `skills.companions` to `uncle-dev-setup` in `.agents/uncle-dev-setup.yaml` must re-key to `uncle-dev-setup-local` — `uncle-dev-load-skill.sh` fails open on an unknown override, so a stale key drops the customization silently rather than erroring. The `.agents/uncle-dev-setup.yaml` filename is also unchanged.
- **`setup-project.sh --non-interactive`** — takes the five workflow preferences from `UNCLE_DEV_PREFERENCES_*` instead of prompting, so an agent can complete a first-time setup after asking the user, with no terminal. Fail-closed: any variable unset or holding a disallowed value aborts before anything is written, and no default is ever applied. Reuses the names `uncle-dev-config.sh` already resolves rather than adding a second convention. Refused without `--update` when a config exists, since the variables would otherwise be silently discarded; `--update --non-interactive` is the idiom for repeated or unattended provisioning.
- **`--update` no longer rewrites the whole `CLAUDE.md` uncle-dev region** — it now replaces only an inner marked span, in place. Project prose, nested `BEGIN GENERATED` blocks, and the region's position in the file all survive. Previously the entire region was deleted and a canned block re-appended at end of file, which destroyed anything a project had added there.
- **`agent_skills_root` resolution** — resolved by authority (a checkout containing the running script, then `CLAUDE_PLUGIN_ROOT`, then the script's parent) and preserved on plain re-runs, so a routine setup no longer silently repoints a project from a developer's clone to a plugin cache. The config template still resolves from the script's own directory.

### Fixed

- **Spec scanner monorepo support** — `packages` added to default roots so `@spec` annotations under `packages/*/src/` (yarn workspaces and similar) are detected and the graph builder can establish spec-to-code relationships.
- **Research document paths** corrected from `.uncle-dev/research/` to `.devlocal/research/`.
- **`/uncle-dev-setup` refusing to run in already-configured projects** — the skill claimed the script would read stdin and silently default every answer. That is true only for first-time setup; whenever `.agents/uncle-dev-setup.yaml` exists the script takes the `SKIP_PREFS=1` branch and never calls `read`. The rule now branches on the same condition the script does.
- **`preferences.tdd-mode` was unreachable through the env override tier** — `uncle-dev-config.sh` derived the variable name by mapping dots to underscores but left hyphens intact, producing `UNCLE_DEV_PREFERENCES_TDD-MODE`, which is not a valid shell identifier. Hyphens now map as well.
- **Post-write config verification was defeated by the env override tier** — the assertion read the value back through `uncle-dev-config.sh`, which resolves the environment ahead of the file. With `UNCLE_DEV_PREFERENCES_SDD_MODE` set it failed spuriously and blamed the template's scalar form, and where the value happened to match it would have passed despite a failed write. Verification now clears that namespace and covers all five preferences rather than `sdd_mode` alone.

## [1.4.1] - 2026-05-30

_Commits `276f84b`, `a8c6754`, `6692486`._

### Added

- **`uncle-dev-custom-me` skill** — scaffolds user-authored override and companion skills, printing the YAML registration block for both modes. Includes companion/override templates and the `uncle-dev-load-skill.sh` loader that resolves active skills and companions from user config.
- **Durable-project-rules best practice** — `.uncle-dev/learns/best-practices/durable-rules-go-to-tracked-files-not-memory-2026-05-30.md`, guidance on putting durable rules in tracked files rather than memory.

### Changed

- Removed the "Documentation Index" section from SKILL.md files and refreshed descriptions across multiple skills.
- Bumped version to `1.4.1` across plugin manifests, install scripts, and related paths.

## [1.3.0]

_Baseline preceding `6692486` (overrides/companions support was added on top of this version)._

[Unreleased]: https://github.com/javierhbr/production-grade-agent-skills/compare/276f84b...HEAD
[1.4.1]: https://github.com/javierhbr/production-grade-agent-skills/compare/6692486~1...276f84b
[1.3.0]: https://github.com/javierhbr/production-grade-agent-skills/releases/tag/v1.3.0

this repo https://github.com/javierhbr/production-grade-agent-skills. its a fork from https://github.com/addyosmani/agent-skills .
the remote repo have https://github.com/addyosmani/agent-skills/releases and I want to know that change from version 0.5.0 til the latest version.
