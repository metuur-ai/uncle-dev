# Claude Code Settings Audit

Read this at Step 7 of setup when Claude Code is a detected tool, or when `/uncle-dev-setup permissions` is run on a project that is already set up.

The audit inspects the repository and proposes a `permissions.allow` list for `.claude/settings.json`: read-only shell commands for the tools the project uses, the uncle-dev skills, and documentation domains for its frameworks. It also suggests MCP servers for detected services. Everything is a proposal; nothing is written until the user approves. (Adapted from the `claude-settings-audit` skill in getsentry/skills, Apache-2.0.)

## Phase 1 — Detect the stack

```bash
ls -a
find . -maxdepth 2 \( -name "*.toml" -o -name "*.json" -o -name "*.lock" -o -name "*.yaml" \
  -o -name "*.yml" -o -name "Makefile" -o -name "Dockerfile" -o -name "*.tf" \) \
  -not -path "./node_modules/*" -not -path "./.git/*" 2>/dev/null | head -50
```

| Category | Indicator files |
|---|---|
| Node.js | `package.json`, `package-lock.json`, `yarn.lock`, `pnpm-lock.yaml`, `bun.lockb`, `tsconfig.json` |
| Python | `pyproject.toml`, `setup.py`, `requirements.txt`, `Pipfile.lock`, `poetry.lock`, `uv.lock` |
| Go | `go.mod` |
| Rust | `Cargo.toml` |
| Ruby | `Gemfile` |
| Java | `pom.xml`, `build.gradle`, `build.gradle.kts` |
| Build | `Makefile`, `Dockerfile`, `docker-compose.yml` |
| Infra | `*.tf`, `kubernetes/`, `helm/` |
| Monorepo | `pnpm-workspace.yaml`, `turbo.json`, `nx.json`, `lerna.json` |

In a monorepo, run the detection at the root and in each workspace package. Propose the union; the settings file lives at the root.

## Phase 2 — Detect frameworks and services

Read the dependency manifests, not just their names: `dependencies` and `devDependencies` in `package.json`, `[project.dependencies]` or `[tool.poetry.dependencies]` in `pyproject.toml`, gem names in `Gemfile`, `[dependencies]` in `Cargo.toml`. Note each framework (React, Next.js, Django, FastAPI, Rails, …) and each hosted service with an SDK or config file in the repo (error tracking, issue tracker, database platform).

## Phase 3 — Read existing settings

```bash
cat .claude/settings.json 2>/dev/null || echo "no .claude/settings.json"
cat .claude/settings.local.json 2>/dev/null || echo "no .claude/settings.local.json"
cat .mcp.json 2>/dev/null || echo "no .mcp.json"
```

Keep every existing `permissions.allow`, `permissions.deny`, and `hooks` entry. The audit adds entries; it never replaces the file or removes a rule. Flag existing allow entries that break the "Never propose" rules below and let the user decide.

## Phase 4 — Build the allow list

### Baseline (always)

```json
[
  "Bash(ls:*)", "Bash(pwd:*)", "Bash(find:*)", "Bash(file:*)", "Bash(stat:*)",
  "Bash(wc:*)", "Bash(head:*)", "Bash(tail:*)", "Bash(cat:*)", "Bash(tree:*)",
  "Bash(git status:*)", "Bash(git log:*)", "Bash(git diff:*)", "Bash(git show:*)",
  "Bash(git branch:*)", "Bash(git remote:*)", "Bash(git tag:*)",
  "Bash(git stash list:*)", "Bash(git rev-parse:*)",
  "Bash(gh pr view:*)", "Bash(gh pr list:*)", "Bash(gh pr checks:*)", "Bash(gh pr diff:*)",
  "Bash(gh issue view:*)", "Bash(gh issue list:*)",
  "Bash(gh run view:*)", "Bash(gh run list:*)", "Bash(gh repo view:*)"
]
```

`gh api` is left out on purpose: it can send write requests. Offer it separately if the user asks, and say why.

### Stack-specific (only what Phase 1 found)

| Detected | Add |
|---|---|
| `package.json` | `node --version` |
| `pnpm-lock.yaml` | `pnpm list`, `pnpm why` |
| `yarn.lock` | `yarn list`, `yarn info`, `yarn why` |
| `package-lock.json` | `npm list`, `npm view`, `npm outdated` |
| `tsconfig.json` | `tsc --version` |
| Any Python | `python --version`, `python3 --version` |
| `uv.lock` | `uv pip list`, `uv tree` |
| `poetry.lock` | `poetry show`, `poetry env info` |
| `Pipfile.lock` | `pipenv graph` |
| `requirements.txt` with no lock file | `pip list`, `pip show`, `pip freeze` |
| `go.mod` | `go version`, `go list`, `go mod graph`, `go env` |
| `Cargo.toml` | `rustc --version`, `cargo --version`, `cargo tree`, `cargo metadata` |
| `Gemfile` | `ruby --version`, `bundle list`, `bundle show` |
| `pom.xml` | `java --version`, `mvn --version`, `mvn dependency:tree` |
| `build.gradle` | `java --version`, `gradle --version`, `gradle dependencies` |
| `Dockerfile` | `docker --version`, `docker ps`, `docker images` |
| `docker-compose.yml` | `docker compose ps`, `docker compose config` |
| `*.tf` | `terraform --version`, `terraform providers`, `terraform state list` |
| `Makefile` | `make --version`, `make -n` |

Write each as `Bash(<command>:*)`. Include only the package manager the project uses: a pnpm project gets no npm or yarn entries, a uv project no pip or poetry entries. With lock files from two managers in different workspaces, include each.

### uncle-dev skills

Skill invocations prompt too. Propose one entry per bundled skill, generated from the installed plugin so the list matches the installed version:

```bash
SKILLS_DIR="${CLAUDE_PLUGIN_ROOT:-$(ls -1d "${HOME}/.claude/plugins/cache/uncle-dev-agent-skills/uncle-dev/"*/ 2>/dev/null | sort -V | tail -1)}/skills"
for d in "${SKILLS_DIR}"/*/; do printf '"Skill(uncle-dev:%s)",\n' "$(basename "$d")"; done
```

### Documentation domains

| Detected | Add `WebFetch(domain:…)` for |
|---|---|
| Any GitHub-hosted repo | `docs.github.com`, `cli.github.com` |
| React | `react.dev` |
| Next.js | `nextjs.org` |
| Vue | `vuejs.org` |
| Express | `expressjs.com` |
| Django | `docs.djangoproject.com` |
| Flask | `flask.palletsprojects.com` |
| FastAPI | `fastapi.tiangolo.com` |
| Rails | `guides.rubyonrails.org`, `api.rubyonrails.org` |
| Go | `pkg.go.dev` |
| Rust | `docs.rs`, `doc.rust-lang.org` |
| Docker | `docs.docker.com` |
| Kubernetes | `kubernetes.io` |
| Terraform | `registry.terraform.io` |

For a framework not listed, propose its official documentation domain only, and name it to the user.

### Never propose

- Commands that change state: install, build, run, test, write, delete, commit, push.
- Project scripts (`./scripts/deploy.sh`, `npm run <anything>`, `make <target>`). Their side effects are unknown.
- Absolute or user-specific paths (`/Users/<name>/…`, `/home/<name>/…`).
- A bare interpreter or shell: `Bash(python:*)`, `Bash(node:*)`, `Bash(bash:*)`. These allow anything.
- `Bash(curl:*)`, `Bash(wget:*)`, or `WebFetch` without a domain.
- Commands for a tool Phase 1 did not find.

## Phase 5 — MCP suggestions

MCP servers go in `.mcp.json`, not `settings.json`. Suggest one only for a service Phase 2 found in the repo and that `.mcp.json` does not already configure. Take the server URL or command from the service's own current documentation instead of writing it from memory, and never put a credential in the file: reference an environment variable.

Do not suggest a GitHub MCP server. uncle-dev drives GitHub through the `gh` CLI, which the baseline above already covers.

## Phase 6 — Present, approve, apply

Present in this order:

```markdown
## Detected
| Category | Found |
|---|---|
| Languages / package manager | … |
| Frameworks | … |
| Services | … |
| Build tools | … |

## Proposed additions to permissions.allow
<JSON array, grouped: baseline, stack, uncle-dev skills, documentation domains>

## Existing entries to review
<entries that break a "Never propose" rule, or "none">

## MCP suggestions
<service → where its config is documented, or "none">
```

Then ask two things: which groups to apply, and whether they go in `.claude/settings.json` (committed, shared with the team) or `.claude/settings.local.json` (personal, gitignored).

After approval, merge the approved entries into the existing `permissions.allow` array, skipping duplicates, and validate:

```bash
python3 -m json.tool .claude/settings.json >/dev/null && echo "valid JSON"
```

Do not touch the `hooks` key. uncle-dev's hooks are owned by the plugin manifest, and `setup-project.sh` removes project-level entries that reference `${CLAUDE_PLUGIN_ROOT}`.
