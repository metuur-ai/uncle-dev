# Skill Token Footprint Reduction — High-Level Design

> Revision 2, after uncle-lead and uncle-senior review (2026-09-14). Packages re-sequenced by tokens actually paid per session rather than tokens on disk; extraction is piloted before it is applied broadly; three requirements that would have weakened a guard, broken the manifest check, or cached a wrong answer were removed.

## Overview

The uncle-dev plugin loads text into an agent's context at three points: skill, command, and agent descriptions on every turn; a session-start slice once per session; and skill, command, and agent bodies when invoked. Research on 2026-09-13 (`.devlocal/research/2026-09-13-token-footprint-skills-commands-agents-rules.md`) measured those layers with tiktoken. 23 of 47 skills exceed 250 lines; 31,353 of their 80,471 body tokens are examples, templates, catalogs, or content another skill owns. Three agents ask to be pasted whole into every spawn prompt, and nine of eleven spawn sites state no model tier, so the routing skill's cheaper tiers never take effect. Commands, hooks, and root files carry repeated blocks and per-call work that add cost without adding instruction.

The review reordered the priorities. Per session, the dominant costs are subagent fan-out and re-pasted agent bodies, then the bodies of the two to four skills actually invoked, then the every-turn slice. The 31K movable figure is an aggregate across skills never all loaded at once; realistic per-session recovery from extraction is a few thousand tokens. Extraction is therefore piloted on one skill, applied to the six largest if the pilot shows agents follow the pointers, and left as a repeatable recipe for the rest.

This change reduces what an agent must read to follow a skill without removing any instruction it needs. It states model tiers at every spawn site, fixes the spawn pattern, removes duplicated blocks, moves non-procedural content behind triggered pointers under a 250-line target with a 350 ceiling for orchestration-heavy skills, shortens descriptions for routing precision, fixes two hook defects, and removes dead files.

## Stakeholders & Impact

**Agents running uncle-dev** in Claude Code, Codex, OpenCode, Goose, and the adapter hosts (Copilot, Cline, Kiro, Pi, Cursor). Orchestrated runs stop paying full-tier prices for bounded retrieval and stop re-injecting agent bodies. The heaviest skills load roughly half as much on invocation, the remainder only when the trigger fires. Adapter hosts, which today receive only `SKILL.md` for three skills, receive the reference files those skills point to.

**Plugin maintainers** get an enforceable size rule inside the existing lint script, and one convention for naming spawned agents across hosts.

**Users with override or companion skills** see no behaviour change: resolution through `uncle-dev-load-skill.sh` does not change, moved content stays inside each skill's directory, and command-side pointers use the plugin-root form that Goose and Codex already rewrite.

**Every host repo** keeps the same destructive-command protection; the guard drops its Python subprocess without changing what it blocks.

## Goals

- Every spawn site in skills and commands names a model tier, tiered agents stay read-only, and the three paste-the-body agents use the named agent type on hosts that have one.
- Every `SKILL.md` targets 250 lines; skills on a short exemption list stay under 350. The check lives in `scripts/lint-skills.sh` and reports before it enforces.
- No instruction is lost: every numbered step, gate, decision rule, output contract, and Verification checklist that exists today still exists, inline or behind a pointer at the original position that names when to load it. Extraction proceeds only after a pilot shows the agent reads the pointed-to file when the trigger fires.
- Repeated blocks exist once: shared bash calls the script that exists, copied code becomes a pointer, and content owned by another skill becomes a pointer to that skill.
- The 18 descriptions over 350 characters are rewritten to state what the skill does and its triggers, preserving every trigger phrase, so routing improves and the every-turn slice shrinks.
- Commands that load the same skill twice load it once; the one command longer than its skill shares its agent prompts with the skill; Working Principles blocks that exist today shrink to the four labels with one sentence each and are not added where absent.
- The destructive-command guard normalizes chains without Python and blocks the same set; the spec-coherence guard runs its scanner once.
- Files that no script, hook, skill, or installer loads leave the plugin surface.

## Non-Goals

- No skill's procedure, gates, or wording is rewritten for style.
- No new skills, no removal of any skill except the `uncle-dev-code-context` tombstone, and no change to which hooks are registered in `hooks/hooks.json`.
- No change to the `SKILL:` / `COMPANION:` loading contract, `uncle-dev-config.sh`, `uncle-dev-detect-mode.sh`, or the setup YAML schema.
- `plugins/uncle-dev/commands/` stays as it is: generated by `sync-plugin.sh`, drift-checked by `check-manifest.sh`. It costs disk, not context.
- The spec-coherence commit gate's block path is dead today because its exit status is captured after `|| true`. Making that gate live is an architectural decision recorded separately; this change only removes the dead second scanner call.
- No tokenizer tooling ships in the plugin. Line count is the enforced measure; token counts are recorded in the research document.
- Extraction on the 15 lighter oversized skills is deferred with the recipe documented, not done here.

## Success Criteria

- `grep` finds a tier statement at every spawn site listed in the LLD, and `agents/*.md` frontmatter matches the tier table.
- `bash scripts/lint-skills.sh` reports zero size violations outside the exemption list and no lint violation count above the pre-change baseline.
- The pilot task on `uncle-dev-test-driven-development` shows the agent reading the extracted reference when the trigger fires, recorded in the research document before the top-six extraction begins.
- Every pointer added names a concrete trigger; a grep for bare "see references" phrasing finds nothing.
- `scripts/tests/run-all.sh` passes, including `check-manifest.sh`, `hook-contract.test.sh`, `hook-toggles.test.sh`, `hook-block-drift.test.sh`, `mode-branch-split.test.sh`, `installer-safety.test.sh`, plus one new test that an allowlisted head with a destructive tail still blocks, and one that every `references/` path named in an installed SKILL.md resolves on every host target.
- The benchmark table still shows 3/3 PASS on the uncle-dev arm.
- tiktoken re-measurement shows the description slice at or below 2,770 tokens and the six extracted bodies at or below half their pre-change total.
