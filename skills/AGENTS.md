# skills

The bundled uncle-dev skills. One directory per skill; `SKILL.md` is what the agent loads.

## Purpose
- Owns: skill bodies and the reference files, templates, and scripts a single skill needs.
- Does NOT own: slash commands (`../commands/`), agent personas (`../agents/`), hooks (`../hooks/`), repo tooling (`../scripts/`), or the skill inventory (`../scripts/lib/manifest.sh`).

## Entry Points
- `<name>/SKILL.md` — frontmatter (`name`, `description`) plus the body.
- `<name>/references/` — material loaded on demand. Older skills keep a reference file beside `SKILL.md`; new ones go under `references/`.

## Contracts & Invariants
- Format authority is `../docs/originals/skill-anatomy.md`. Every skill has Overview, When to Use, Process, Common Rationalizations, Red Flags, Verification.
- `name` equals the directory name. The description states what the skill does, then when to use it; it is the only text the agent sees when choosing a skill.
- `SKILL.md` stays under 500 lines. Depth goes to a reference file.
- Every pointer to a reference file names the situation that triggers reading it. A bare "see references/" is not allowed.
- One owner per piece of guidance. Other skills point to the owner in at most two lines.
- Sections between `UNCLE_DEV:BRANCH:<mode>:START/END` markers are split by SDD mode; keep edits inside the right branch.
- Adding, renaming, or removing a skill directory means updating `../scripts/lib/manifest.sh`; `../scripts/check-manifest.sh` enforces the copies.
- Config is read only through `../scripts/uncle-dev-config.sh`.

## Patterns
After editing a skill:
1. `bash scripts/lint-skills.sh skills/<name>`
2. `python3 scripts/scan-skill.py --baseline scripts/scan-skill.baseline skills/<name>`
3. `bash scripts/check-manifest.sh` if a directory was added or removed.

## Anti-patterns
- Never copy guidance from another skill; point to it.
- Never add a skill that is advice without a process and a verification step.
- Never add a reference file without a routed "read this when" pointer in `SKILL.md`.

## Related Context
- Tooling: `../scripts/AGENTS.md`
- Trigger tests: `../benchmarks/AGENTS.md`
