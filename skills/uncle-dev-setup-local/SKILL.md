---
name: uncle-dev-setup-local
description: Wires uncle-dev fully into a target project for Claude Code, Codex, and/or OpenCode. Installs the plugin for each detected tool, scaffolds required directories, writes the project config file, verifies plugin-owned Claude hooks and reports Codex hook compatibility, adds uncle-dev rules to CLAUDE.md or AGENTS.md, and audits Claude Code settings to propose a read-only permission allowlist. Use when setting up uncle-dev in a new or existing project, when hooks are not firing, when the session does not load the Skill Discovery flowchart on start, or when auditing `.claude/settings.json` permissions.
---

## Overview

The install scripts (`install-claude.sh`, `install-codex.sh`, `install-opencode.sh`) copy plugin files globally but do not configure any target project. This skill closes that gap: it detects which AI coding tools are active, runs the correct install for each, and wires uncle-dev into the current project directory — hooks, rules, directories, and config — so every subsequent session is fully equipped.

Supported tools: Claude Code, Codex, OpenCode. All three can be configured in a single run.

## When NOT to Use

- The project is the uncle-dev repository itself — do not run setup inside `agent-skills/`
- uncle-dev is already fully configured — check Step 1 before re-running
- You are using Cursor, Windsurf, or GitHub Copilot — see `docs/originals/cursor-setup.md`, `docs/originals/windsurf-setup.md`, `docs/originals/copilot-setup.md`

## Fast Path — setup-project.sh

MANDATORY: Steps 1, 3, 4, 5, and 6 MUST be carried out by running the setup script. Step 7 (settings audit) is not in the script; the agent runs it afterwards. "Manually" here means hand-writing `.agents/uncle-dev-setup.yaml` or choosing preference values on the user's behalf — never do either. It does **not** mean the agent may not execute the script. When the agent may run it, and how, is set out in the table below.

The script ships inside the plugin cache after `install-claude.sh` runs. Locate it:

```bash
# Resolution order: CLAUDE_PLUGIN_ROOT → newest versioned plugin cache
SETUP_SCRIPT="${CLAUDE_PLUGIN_ROOT:-}/scripts/setup-project.sh"
[ -f "${SETUP_SCRIPT}" ] || SETUP_SCRIPT="$(
  _cache_dir=$(ls -1d "${HOME}/.claude/plugins/cache/uncle-dev-agent-skills/uncle-dev/"*/ 2>/dev/null | sort -V | tail -1)
  echo "${_cache_dir}scripts/setup-project.sh"
)"
```

Run from the target project root. `PROJECT_ROOT` is `$(pwd)`, so an incorrect working directory silently configures the wrong project — always `cd` to the target first.

Whether the agent may run the script turns on a single question: will it prompt? It prompts only when `.agents/uncle-dev-setup.yaml` is absent and `--update` was not passed. Otherwise it takes the `SKIP_PREFS=1` branch and never calls `read`.

| Situation | Command | Agent may run it? |
| --- | --- | --- |
| Config exists, no `--update` | `bash "${SETUP_SCRIPT}"` | **Yes** — prompts for nothing; refreshes tool fields only |
| First-time, answers in hand | `UNCLE_DEV_PREFERENCES_*=… bash "${SETUP_SCRIPT}" --non-interactive` | **Yes**, but only after asking the user all five questions |
| First-time, user prefers a terminal | `bash "${SETUP_SCRIPT}"` | The user runs it |
| Change existing preferences | `UNCLE_DEV_PREFERENCES_*=… bash "${SETUP_SCRIPT}" --update --non-interactive` | **Yes**, after re-asking all five |

`--non-interactive` sources the five preferences from the environment and is fail-closed: any that are unset or hold a disallowed value abort the run before anything is written, so no preference can be silently defaulted. These are the same names `uncle-dev-config.sh` resolves for its override tier:

| Variable | Allowed values |
| --- | --- |
| `UNCLE_DEV_PREFERENCES_SDD_MODE` | `openspec` \| `lid-ears` |
| `UNCLE_DEV_PREFERENCES_SPEC_ANNOTATIONS` | `true` \| `false` |
| `UNCLE_DEV_PREFERENCES_TDD_MODE` | `strict` \| `lite` |
| `UNCLE_DEV_PREFERENCES_EXECUTION_PROFILE` | `fast` \| `balanced` \| `strict` |
| `UNCLE_DEV_PREFERENCES_GRAPHIFY` | `true` \| `false` |

Ask the user each question, then pass their answers. Never guess one, and never write the config file by hand.

Passing `--non-interactive` on its own against an existing config is refused: preferences would be preserved and the variables ignored, so the run would report success having applied nothing. Pair it with `--update` instead. That pairing is also the idiom for repeated or unattended provisioning — a bare `--non-interactive` would succeed on a clean checkout and then fail on every run after the first.

`--update` re-asks all preference questions and overwrites the existing `.agents/uncle-dev-setup.yaml` preferences. Tool detection is always re-run. Use it whenever the user says "change my SDD mode", "switch to lid-ears", or "update my uncle-dev config".

After the script completes, only Step 2 (plugin installation) may need manual attention:

```bash
jq '.plugins | keys[]' ~/.claude/plugins/installed_plugins.json 2>/dev/null | grep -q '^"uncle-dev@'
```

If the key is not present: `bash <AGENT_SKILLS_ROOT>/scripts/install-claude.sh`, then restart Claude Code.

Proceed with the manual steps below only if `setup-project.sh` fails or bash is unavailable.

---

## Core Process

### Step 1 — Detect active tools

Run all detection checks and record results:

```bash
# Claude Code
[ -d ~/.claude/plugins ] && echo "claude-code: detected" || echo "claude-code: not found"

# Codex
[ -f ~/.agents/plugins/marketplace.json ] || [ -d ~/plugins ] \
  && echo "codex: detected" || echo "codex: not found"

# OpenCode
[ -d ~/.config/opencode ] || [ -f AGENTS.md ] \
  && echo "opencode: detected" || echo "opencode: not found"
```

Also check existing project config and state:

```bash
[ -f .agents/uncle-dev-setup.yaml ] && echo "config: EXISTS (will preserve)" || echo "config: MISSING"
[ -f .claude/settings.json ]        && echo ".claude/settings.json: EXISTS" || echo "MISSING"
[ -f CLAUDE.md ]                    && echo "CLAUDE.md: EXISTS" || echo "MISSING"
[ -f AGENTS.md ]                    && echo "AGENTS.md: EXISTS" || echo "MISSING"
```

Record which tools are detected. Proceed with setup for all detected tools. If none are found, report and stop.

---

### Step 2 — Install uncle-dev plugin (per tool)

Locate the `agent-skills` repository root. Check common locations:

```bash
# Try environment variable first
echo "${UNCLE_DEV_ROOT:-not-set}"

# Then common locations
ls ~/others/ai-agents/production-grade-agent-skills 2>/dev/null && echo "found at ~/others/ai-agents/production-grade-agent-skills"
ls ~/agent-skills 2>/dev/null && echo "found at ~/agent-skills"
ls ./agent-skills 2>/dev/null && echo "found at ./agent-skills"
```

Record the path as `AGENT_SKILLS_ROOT`. If not found, guide the user to clone it or use the marketplace install path.

#### Claude Code

Check if already installed:

```bash
jq '.plugins | keys[]' ~/.claude/plugins/installed_plugins.json 2>/dev/null | grep -q '^"uncle-dev@' && echo "true" || echo "false"
```

If not installed:

- With local clone: `bash "${AGENT_SKILLS_ROOT}/scripts/install-claude.sh"`
- Without clone: `/plugin install uncle-dev@uncle-dev-agent-skills`

Re-verify:

```bash
jq '.plugins | keys[]' ~/.claude/plugins/installed_plugins.json 2>/dev/null | grep -q '^"uncle-dev@' && echo "true" || echo "false"
# must return: true
```

#### Codex

Check if already installed:

```bash
[ -f ~/plugins/uncle-dev/.codex-plugin/plugin.json ] && echo "installed" || echo "not-installed"
# or for local scope:
[ -f plugins/uncle-dev/.codex-plugin/plugin.json ] && echo "installed (local)" || echo "not-installed (local)"
```

If not installed:

- User scope: `bash "${AGENT_SKILLS_ROOT}/scripts/install-codex.sh"`
- Local scope: `bash "${AGENT_SKILLS_ROOT}/scripts/install-codex.sh --scope local ."`

The script handles marketplace registration in `.agents/plugins/marketplace.json` automatically.

#### OpenCode

Check if already installed:

```bash
[ -f ~/.config/opencode/AGENTS.md ] && echo "global installed" || echo "not installed globally"
[ -f AGENTS.md ] && echo "local AGENTS.md exists" || echo "no local AGENTS.md"
[ -d .opencode/skills ] && echo "local skills installed" || echo "no local skills"
```

If not installed:

- Global: `bash "${AGENT_SKILLS_ROOT}/scripts/install-opencode.sh --scope global"`
- Local: `bash "${AGENT_SKILLS_ROOT}/scripts/install-opencode.sh --scope local ."`

---

### Step 3 — Scaffold directories and write project config

Create required directories (all tools):

```bash
mkdir -p openspec/specs openspec/changes .uncle-dev/learns .devlocal .agents
```

Before writing the config, ask the user the following preference questions. Accept a one-word answer or Enter to take the default:

```
1. SDD mode — how should /uncle-dev-spec start requirements work?
   [openspec] scaffold OpenSpec change first, EARS near end
   [lid-ears] elicit requirements via LID EARS first, OpenSpec tracks them after (default)
   → sdd_mode: ___

2. TDD mode — how strict should test workflow be?
   [strict] full red-green-refactor and prove-it for bugs
   [lite] focused tests for complex/critical logic (default)
   → tdd-mode: ___

3. Execution profile — speed vs guardrails?
   [fast] fastest inner loop, advisory non-critical checks
   [balanced] targeted checks during build, full checks before merge (default)
   [strict] full checks and blocking guards
   → execution_profile: ___

4. Spec annotations — require @spec IDs linking code to specs? [Y/n]
   → spec_annotations: true/false

5. Graphify — have you run `graphify .` on this project? [y/N]
   → graphify: true/false
```

Write `.agents/uncle-dev-setup.yaml` from the colocated template (`uncle-dev-setup.template.yaml`), substituting:

- `project.name` ← `$(basename $(pwd))`
- `setup_date` ← today's date (YYYY-MM-DD)
- `tool.active` ← list of detected tools from Step 1 (e.g., `[claude-code, codex]`)
- `tool.agent_skills_root` ← the `AGENT_SKILLS_ROOT` path found in Step 2
- `preferences.sdd_mode` ← answer from question 1 (default: `lid-ears`)
- `preferences.tdd-mode` ← answer from question 2 (default: `lite`)
- `preferences.execution_profile` ← answer from question 3 (default: `balanced`)
- `preferences.spec_annotations` ← answer from question 4 (default: `true`)
- `preferences.graphify` ← answer from question 5 (default: `false`)

Validate the written config before finishing:

```bash
bash scripts/uncle-dev-config.sh --validate
```

If validation fails, fix `.agents/uncle-dev-setup.yaml` using the schema in `scripts/uncle-dev-setup.schema.json` and re-run validation.

If `.agents/uncle-dev-setup.yaml` already exists, read the current values via `bash scripts/uncle-dev-config.sh <key.path>` and preserve fields that are already customized. Never open `.agents/uncle-dev-setup.yaml` directly — use the helper for all reads. Only update `tool.*` fields and any preference whose current value is still the template default.

---

### Step 4 — Verify hook ownership and host compatibility

Verify each detected host separately. The manifest below belongs to Claude Code;
the Codex compatibility section applies even when Claude Code is not installed.

Read the eight `hooks.*` toggles with per-key scalar calls. Do **not** use `--list hooks`: `--list` only iterates arrays and exits silently on a mapping, so it prints nothing and every hook would look disabled.

```bash
for k in session_start pre_commit spec_coherence openspec_guard \
         destructive_command_guard knowledge_capture_nudge wrap_nudge test_resource_guard; do
  printf '%-26s %s\n' "$k" "$(bash "${AGENT_SKILLS_ROOT}/scripts/uncle-dev-config.sh" hooks.$k true)"
done
```

A toggle absent from an older config resolves to `true`; leave the file alone. Read config only through the helper. These are runtime toggles, not proof that a hook is registered or active.

Claude hooks are owned by the enabled plugin. Do not inject the following block into `.claude/settings.json`: `setup-project.sh` removes project-level entries containing `${CLAUDE_PLUGIN_ROOT}`. Preserve unrelated hooks. Verify plugin registration and actual hook execution instead.

Full hook set (reference only, not project settings to install). This block must match `hooks/hooks.json` exactly; `scripts/tests/hook-block-drift.test.sh` checks it. The quoted plugin-root paths belong to the plugin manifest.

```json
{
  "hooks": {
    "SessionStart": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "bash \"${CLAUDE_PLUGIN_ROOT}/hooks/session-start.sh\""
          }
        ]
      }
    ],
    "UserPromptSubmit": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "bash \"${CLAUDE_PLUGIN_ROOT}/hooks/uncle-dev-mode.sh\""
          }
        ]
      }
    ],
    "PreToolUse": [
      {
        "matcher": "Edit|Write",
        "hooks": [
          {
            "type": "command",
            "command": "bash \"${CLAUDE_PLUGIN_ROOT}/hooks/check-agents-md.sh\""
          },
          {
            "type": "command",
            "command": "bash \"${CLAUDE_PLUGIN_ROOT}/hooks/openspec-guard.sh\""
          },
          {
            "type": "command",
            "command": "bash \"${CLAUDE_PLUGIN_ROOT}/hooks/spec-coherence-guard.sh\""
          }
        ]
      },
      {
        "matcher": "Bash",
        "hooks": [
          {
            "type": "command",
            "command": "bash \"${CLAUDE_PLUGIN_ROOT}/hooks/pre-commit-guard.sh\""
          },
          {
            "type": "command",
            "command": "bash \"${CLAUDE_PLUGIN_ROOT}/hooks/destructive-command-guard.sh\""
          },
          {
            "type": "command",
            "command": "bash \"${CLAUDE_PLUGIN_ROOT}/hooks/spec-coherence-guard.sh\""
          }
        ]
      }
    ],
    "PostToolUse": [
      {
        "matcher": "Bash",
        "hooks": [
          {
            "type": "command",
            "command": "bash \"${CLAUDE_PLUGIN_ROOT}/hooks/knowledge-capture-nudge.sh\""
          },
          {
            "type": "command",
            "command": "bash \"${CLAUDE_PLUGIN_ROOT}/hooks/test-resource-guard.sh\""
          }
        ]
      }
    ],
    "Notification": [
      {
        "matcher": "permission_prompt",
        "hooks": [
          {
            "type": "command",
            "command": "bash \"${CLAUDE_PLUGIN_ROOT}/hooks/permission-notify.sh\""
          }
        ]
      }
    ],
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "bash \"${CLAUDE_PLUGIN_ROOT}/hooks/gate-notify.sh\""
          },
          {
            "type": "command",
            "command": "bash \"${CLAUDE_PLUGIN_ROOT}/hooks/wrap-nudge.sh\""
          }
        ]
      }
    ],
    "SubagentStop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "bash \"${CLAUDE_PLUGIN_ROOT}/hooks/critic-verdict.sh\""
          }
        ]
      }
    ]
  }
}
```

Runtime toggles — the corresponding scripts return without work when their toggle is `false`:

| Hook script | Toggle |
|-------------|--------|
| `session-start.sh` | `hooks.session_start` |
| `openspec-guard.sh` | `hooks.openspec_guard` |
| `spec-coherence-guard.sh` (both matchers) | `hooks.spec_coherence` |
| `pre-commit-guard.sh` | `hooks.pre_commit` |
| `destructive-command-guard.sh` | `hooks.destructive_command_guard` |
| `knowledge-capture-nudge.sh` | `hooks.knowledge_capture_nudge` |
| `test-resource-guard.sh` | `hooks.test_resource_guard` |
| `wrap-nudge.sh` | `hooks.wrap_nudge` |
| `check-agents-md.sh`, `uncle-dev-mode.sh`, `permission-notify.sh`, `gate-notify.sh` | none — registered by the plugin |
| `critic-verdict.sh` | none — records only; `pre-commit-guard.sh` acts on it in the strict profile |

Do not filter or rewrite the shared plugin manifest for one project; the scripts read project toggles at runtime.

Hook-to-toggle mapping:
| Hook command | Toggle |
|---|---|
| `session-start.sh` | `hooks.session_start` |
| `pre-commit-guard.sh` | `hooks.pre_commit` |
| `spec-coherence-guard.sh` | `hooks.spec_coherence` |
| `openspec-guard.sh` | `hooks.openspec_guard` |
| `destructive-command-guard.sh` | `hooks.destructive_command_guard` |
| `knowledge-capture-nudge.sh` | `hooks.knowledge_capture_nudge` |
| `wrap-nudge.sh` | `hooks.wrap_nudge` |
| `test-resource-guard.sh` | `hooks.test_resource_guard` |

`wrap-nudge.sh` reads thresholds from `.agents/uncle-dev-setup.yaml`:

- `preferences.wrap_trigger.context_window_percent` (default `70`)
- `preferences.wrap_trigger.total_tokens` (default `130000`)

When either threshold is reached, it nudges the user to run `/uncle-dev-wrap` and create a resumable handoff.

`test-resource-guard.sh` runs after `Bash` commands and reads its threshold from `.agents/uncle-dev-setup.yaml`:

- `preferences.test_resource_guard.orphan_threshold` (default `40`)

When a test-runner command leaves more orphaned runtime processes alive than the threshold, it reports a suspected resource leak and points at the missing teardown. It advises only — it never kills processes, since orphans may be legitimate MCP servers, dev servers, or dashboards.

Codex supports hooks, but this installer does not activate the Claude hook manifest in Codex. Before porting, adapt patch inputs, output JSON, runtime paths, and unsupported events; then validate hook discovery and trust. Do not mark Codex hooks active because config toggles are true or files exist. See [Codex installation and hook compatibility](../../docs/improved/guides/tool-setup/codex.md). OpenCode hook support must be verified separately; do not infer it from the Claude manifest.

---

### Step 5 — Inject rules (tool-specific)

#### Claude Code — inject CLAUDE.md rules block

Check if `CLAUDE.md` already contains `<!-- uncle-dev -->`. If yes, skip.

If `CLAUDE.md` does not exist, create it. Then append:

```markdown
<!-- uncle-dev -->

## uncle-dev

This project uses uncle-dev engineering skills for structured AI-assisted development.

### Skills by Phase

**Define:** uncle-dev-codebase-research, uncle-dev-spec-driven-development, uncle-dev-design-architecture-docs, uncle-dev-decision-acknowledgment
**Plan:** uncle-dev-planning-and-task-breakdown
**Build:** uncle-dev-incremental-implementation, uncle-dev-test-driven-development, uncle-dev-spec-traceability, uncle-dev-context-engineering, uncle-dev-frontend-ui-engineering, uncle-dev-api-and-interface-design
**Verify:** uncle-dev-browser-testing-with-devtools, uncle-dev-debug-error
**Review:** uncle-dev-code-review-and-quality, uncle-dev-security-and-hardening, uncle-dev-performance-optimization
**Ship:** uncle-dev-git-workflow-and-versioning, uncle-dev-shipping-and-launch, uncle-dev-documentation-and-adrs
**Capture:** uncle-dev-learning-capture
**Maintain:** uncle-dev-learning-maintenance

### Conventions

- Architecture flows HLD → LLD → EARS specs → tests → code
- Code and tests reference durable behavior via `@spec` annotations
- OpenSpec artifacts tracked in `openspec/changes/<change-id>/` (proposal, design, tasks, execution, handoff)
- Personal scratchpad in `.devlocal/<user>/` (gitignored, not shared)
- Team learnings captured in `.uncle-dev/learns/`
- Override and companion skills are defined in `.agents/uncle-dev-setup.yaml` (`skills.overrides`, `skills.companions`) and authored via `/uncle-dev-custom-me`

### Skill loading

When a command prints `SKILL: <ref>` lines, read each `<ref>` as the active skill — if `<ref>` is `uncle-dev:<name>`, use the bundled plugin skill; if it is a file path, read that file instead. When a command also prints `COMPANION: <path>` lines, read each companion file **after** the active skill and merge its `## Companion Additions` (plus any optional `## Additional Red Flags`, `## Project-Specific Patterns`, `## Local Verification Steps`) into your working context. (Claude Code only — Codex and OpenCode commands do not emit these lines today; they fall back to the base skill.)

### Workflow rules

- Run `/uncle-dev-spec` before any non-trivial feature (`preferences.sdd_required: true`)
- Run `/uncle-dev-plan` after spec, before coding
- Run `/uncle-dev-custom-me` to add a project-specific override or companion skill, then verify with `bash scripts/uncle-dev-config.sh --validate` and `bash scripts/uncle-dev-load-skill.sh <base-skill>`
<!-- /uncle-dev -->
```

#### OpenCode — check AGENTS.md

`install-opencode.sh` already writes `AGENTS.md`. Verify it was created:

```bash
[ -f AGENTS.md ] && echo "AGENTS.md: OK" || echo "AGENTS.md: MISSING — re-run install-opencode.sh"
```

If the project has a local `AGENTS.md` but it does not reference `/uncle-dev-setup`, append the command entry:

```markdown
| /uncle-dev-setup | uncle-dev-setup |
```

to the appropriate command table in AGENTS.md.

#### Codex — activate the plugin and verify project instructions

`install-codex.sh` stages the plugin and native agents. Run its printed activation command and start a new task. Verify command entries, ordinary skills, and native agent definitions separately.

Bundled root rules are not automatically project instructions. Check the target project's `AGENTS.md` and its referenced root instructions. `setup-project.sh` currently injects the shared rules block only when Claude Code is detected; report missing Codex-only project wiring rather than claiming full configuration. Do not overwrite existing project instructions. See the Codex guide above for the required installation contract and known gaps.

---

### Step 6 — Gitignore and verification

Add `.devlocal/` to `.gitignore` (all tools):

```bash
grep -qxF '.devlocal/' .gitignore 2>/dev/null || echo '.devlocal/' >> .gitignore
```

Print the verification summary, marking each item per detected tool:

```
uncle-dev setup complete
─────────────────────────────────────────────
Common (all tools)
 [✓/✗] openspec/           exists
 [✓/✗] .uncle-dev/learns/  exists
 [✓/✗] .devlocal/          exists
 [✓/✗] .agents/            exists
 [✓/✗] .agents/uncle-dev-setup.yaml  written
 [✓/✗] .agents/uncle-dev-setup.yaml  schema-valid (`bash scripts/uncle-dev-config.sh --validate`)
 [✓/✗] .gitignore          contains .devlocal/

Claude Code
 [✓/✗/—] Plugin in installed_plugins.json
 [✓/✗/—] Plugin hook manifest  owns uncle-dev hooks (no duplicate project entries)
 [✓/✗/—] CLAUDE.md              contains <!-- uncle-dev --> block
 [✓/✗/—] Settings audit         proposed (applied N entries / declined)

Codex
 [✓/✗/—] Plugin bundle in plugins/uncle-dev/ (or ~/plugins/uncle-dev/)
 [✓/✗/—] .agents/plugins/marketplace.json  contains uncle-dev entry

OpenCode
 [✓/✗/—] AGENTS.md              exists and references uncle-dev skills
 [✓/✗/—] .opencode/skills/      populated (or ~/.config/opencode/skills/)

─────────────────────────────────────────────
Next steps:
  1. Open .agents/uncle-dev-setup.yaml — set project.type, language, framework
  2. Claude Code: restart to activate hooks
  3. Codex: activate with the printed `codex plugin add` command; open a new task
  4. OpenCode: verify AGENTS.md is loaded in your session
```

---

### Step 7 — Audit Claude Code settings (Claude Code only)

Skip this step when Claude Code is not a detected tool. It also runs on its own via `/uncle-dev-setup permissions`.

`setup-project.sh` only cleans `.claude/settings.json`; it grants no permissions, so a freshly set-up project still prompts for every `ls`, `git status`, and skill invocation. Read `references/settings-audit.md` and follow its six phases:

1. Detect the stack (languages, package manager, build tools, monorepo layout).
2. Detect frameworks and services from the dependency manifests.
3. Read the existing `.claude/settings.json`, `.claude/settings.local.json`, and `.mcp.json`.
4. Build the proposed `permissions.allow` list: read-only baseline, commands for detected tools only, uncle-dev skills, documentation domains.
5. Suggest MCP servers for detected services (never a GitHub one; uncle-dev uses `gh`). Then (5b) check subagent model settings: warn on `CLAUDE_CODE_SUBAGENT_MODEL=haiku`, `..._FORCE=1`, or an advisor ranked below the main model.
6. Present the proposal, ask which groups to apply and to which file, merge after approval, validate the JSON.

This step proposes; the user decides. Never write a permission the user has not approved, never replace existing entries, and never touch the `hooks` key. If the user declines, record "settings audit: declined" in the summary and move on.

---

## Common Rationalizations

| Rationalization                                          | Reality                                                                                                                                        |
| -------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------- |
| "install-claude.sh already set everything up"            | The install script copies plugin files globally — it never writes to your project's `.claude/settings.json`, CLAUDE.md, or directory structure |
| "I only need one tool, skip the others"                  | The skill checks what is installed and skips tools that aren't detected — no manual skipping needed                                            |
| "Codex doesn't need hooks, so setup is pointless for it" | The shared directories (`openspec/`, `.uncle-dev/`) and `.agents/uncle-dev-setup.yaml` config apply to all tools regardless of hooks           |
| "AGENTS.md is already there from the repo"               | The project AGENTS.md (if it exists) may be a generic placeholder — this step ensures the `/uncle-dev-setup` command entry is registered       |
| "The hooks are optional — the skill still works"         | Without hooks, commits bypass quality checks, the session never loads the Skill Discovery flowchart, and spec coherence is never enforced      |
| "I'll add the CLAUDE.md rules manually later"            | Without the rules block, the agent starts each session with no awareness of uncle-dev workflows and will skip the SDD gate                     |
| "I'll just allow `Bash(*)` so the prompts stop"          | That removes the gate for every command, including destructive ones. The Step 7 audit allows only read-only commands for tools the project uses |
| "The allowlist is obviously safe, I'll write it directly" | Permissions are the user's security boundary. Step 7 proposes; nothing is written to `.claude/settings.json` until the user approves it        |

## Red Flags

- Session starts without the Skill Discovery flowchart being printed (Claude Code: SessionStart hook not wired)
- Commits go through with placeholder messages or console.log left in staged files (pre-commit-guard missing)
- CLAUDE.md exists but has no `<!-- uncle-dev -->` block (Step 5 Claude Code section was skipped)
- AGENTS.md exists but has no uncle-dev command table (Step 5 OpenCode section was skipped)
- `.agents/uncle-dev-setup.yaml` is absent (Step 3 was skipped, project config unknown)
- `tool.active` in config is empty (Step 1 detection failed, setup ran without a known target)
- Codex cannot find uncle-dev skills (plugin not registered in marketplace.json)
- `.devlocal/` is tracked in git (Step 6 gitignore step was skipped)
- `permissions.allow` gained entries the user never saw, or lost entries it had before (Step 7 wrote without approval or replaced the list)
- The allowlist contains a bare interpreter (`Bash(python:*)`, `Bash(bash:*)`), a project script, a state-changing command, or an absolute user path
- The allowlist contains commands for a package manager the project does not use

## Verification

- [ ] `.agents/uncle-dev-setup.yaml` exists and `tool.active` lists the correct tools
- [ ] `openspec/`, `.uncle-dev/learns/`, `.devlocal/`, `.agents/` all exist
- [ ] `git check-ignore .devlocal/` returns `.devlocal/`

Claude Code:

- [ ] `jq '.plugins | keys[]' ~/.claude/plugins/installed_plugins.json 2>/dev/null | grep -q '^"uncle-dev@'` exits 0
- [ ] Enabled Claude plugin registers `session-start.sh`; project settings do not duplicate plugin-root hooks
- [ ] `CLAUDE.md` contains `<!-- uncle-dev -->` and `<!-- /uncle-dev -->`
- [ ] Restart Claude Code in the project — session prints the Skill Discovery flowchart
- [ ] Run `git commit -m "x"` — `pre-commit-guard.sh` blocks it
- [ ] Settings audit was presented; the user approved or declined it explicitly
- [ ] If applied: `python3 -m json.tool .claude/settings.json` exits 0, every pre-existing `permissions` and `hooks` entry is still present, and no entry breaks the "Never propose" rules in `references/settings-audit.md`

Codex:

- [ ] `plugins/uncle-dev/.codex-plugin/plugin.json` exists (local) or `~/plugins/uncle-dev/` exists (user)
- [ ] Marketplace contains uncle-dev and the plugin has been activated
- [ ] Full command entry `$command-uncle-dev-spec` is available in a new task
- [ ] Native agents exist in the selected `.codex/agents/` scope
- [ ] Project instructions are loaded separately from bundled rule references
- [ ] Hook status is reported accurately: Uncle Dev hooks are not yet activated in Codex

OpenCode:

- [ ] `AGENTS.md` exists at project root or `~/.config/opencode/AGENTS.md` exists
- [ ] `.opencode/skills/` is populated (local) or `~/.config/opencode/skills/` (global)
- [ ] Verify with: `opencode agent list` or check that `/uncle-dev-spec` is recognized in a session
