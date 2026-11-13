# GitHub Actions Workflow Security Review

Read this when you create or change a file under `.github/workflows/`, an `action.yml`, or a script a workflow runs.

The goal is to find ways someone without write access can make a workflow run their code or leak its credentials. Report a finding only when you can describe the attack end to end. (Adapted from the `gha-security-review` skill in getsentry/skills, Apache-2.0.)

## Threat model

The attacker can open a pull request from a fork, open issues, and post comments. They cannot push to branches or start `workflow_dispatch` runs. Anything that needs write access to exploit is out of scope: `workflow_dispatch` inputs, `schedule` runs, `push` to protected branches, and `workflow_call` with internal callers only.

## Checks

Read the full workflow file for each check. Grep output alone is not evidence.

| # | Check | Look for |
|---|---|---|
| 1 | Fork code with privileges | `pull_request_target` (or `workflow_run`) that checks out the PR head (`ref:` set to the head SHA or ref) and then runs anything from that checkout: scripts, `npm install`, local actions under `./.github/actions/` |
| 2 | Expression injection | `${{ }}` inside a `run:` block where the value is attacker-set text: PR title or body, branch name, comment body, issue title, commit message, author name |
| 3 | Comment-triggered commands | `issue_comment` workflows that run commands without checking `author_association` or a permission lookup |
| 4 | Credential reach | Long-lived tokens (PATs, deploy keys, cloud keys) present in a job that also runs untrusted code or input |
| 5 | Config poisoning | Workflows that check out PR code and then load instructions or config from it: `CLAUDE.md`, `AGENTS.md`, `.cursorrules`, `Makefile`, shell scripts, package manifests |
| 6 | Third-party actions | External actions or reusable workflows referenced by tag or branch in a job that holds secrets, an OIDC token, write permissions, or release, deploy, or signing power |
| 7 | Token scope | Missing `permissions:` block, or `write` scopes the job does not use |
| 8 | Runners and caches | Self-hosted runners reachable from fork PRs; caches or artifacts written by untrusted jobs and read by trusted ones |

Fix patterns: pass untrusted values through `env:` and quote the shell variable (`"$TITLE"`) instead of interpolating `${{ }}`; split privileged work into a separate job that never checks out fork code; pin third-party actions to a full commit SHA; set `permissions:` at the top with the minimum scopes and widen per job.

## Do not flag

| Pattern | Why it is safe |
|---|---|
| `pull_request_target` that never checks out fork code | Attacker code never runs |
| `pull_request` (not `_target`) | Runs with a read-only token and no secrets on forks |
| Numeric or repo-owned values in `run:` (`pull_request.number`, `github.repository`, SHAs) | Not attacker-controlled text |
| `${{ }}` in `if:`, `with:`, or `env:` | Evaluated by the Actions runtime, not the shell |
| `${{ secrets.* }}` | Not an injection vector |
| First-party `actions/*` and `github/*` on version tags | Outside the third-party pinning rule |
| Local actions under `./.github/actions/` | Not supply chain (review them under check 1) |
| Unpinned third-party action in an unprivileged, read-only job | Nothing to steal or change |

## Confidence

Follow "Reporting Findings: Confidence Before Severity" in `uncle-dev-security-and-hardening`. A High-confidence workflow finding has all five parts:

1. Entry point: fork PR, comment, branch name
2. Payload: the actual text or file the attacker supplies
3. Execution: how the payload runs (shell expansion, checkout plus script)
4. Impact: token theft, code execution, write access to the repo
5. Steps an attacker would follow

Missing any part makes it "needs verification". Check existing mitigations first: `env:` wrapping, `author_association` checks, restricted `permissions:`, SHA pins.

## Report

```markdown
## Workflow Security Review

### Findings
#### [Title] (Critical / High / Medium)
- Workflow: `.github/workflows/<file>.yml:<line>`
- Trigger: <event>
- Attack: <entry point → payload → execution>
- Impact: <what the attacker gains>
- Fix: <changed YAML>

### Needs verification
<what is unconfirmed and how to confirm it>

### Reviewed and cleared
<workflows read in full with no finding>
```

No finding is a valid result. Say which workflows were read and cleared.
