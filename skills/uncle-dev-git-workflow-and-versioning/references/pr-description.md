# Pull Request Descriptions

Read this when opening a pull request or when follow-up commits change what an open one does.

A PR body is a cover note for the reviewer. It is not a changelog, a template to fill in, a validation log, or a file-by-file summary. (Adapted from the `pr-writer` skill in getsentry/skills, Apache-2.0.)

## 1. Inspect the whole branch

Requires an authenticated `gh`.

```bash
git status --porcelain
gh pr view --json number,title,body,baseRefName 2>/dev/null   # empty → no PR yet
gh repo view --json defaultBranchRef --jq .defaultBranchRef.name
git log "$BASE"..HEAD --oneline
git diff "$BASE"...HEAD
```

`BASE` is the open PR's `baseRefName`, or the default branch when no PR exists. Describe the full diff against `BASE`, never just the last commit or the existing PR text. If you are on the default branch, create a feature branch first. Commit intended changes before writing.

## 2. Title

`<type>(<scope>): <subject>` or `<type>: <subject>`, matching the commit convention in `SKILL.md`.

- Name the dominant change across the branch, with the narrowest accurate type and scope.
- Use `!` only when an external contract breaks, and name the broken surface in the body.
- No vague subjects: `update`, `cleanup`, `misc`, `address feedback`. No trailing period.
- On an update, keep the title only if it still describes the whole diff. Otherwise rewrite it.

## 3. Body: pick the smallest shape that fits

| Change | Include |
|---|---|
| Small or obvious | One short paragraph. No headings. |
| Feature, bug fix, refactor | What behavior changed and its effect. Add root cause, what did not change, or a non-obvious approach only when relevant. |
| Contract or breaking change | The affected API, schema, payload, config, permission, storage, or CLI surface, plus compatibility and migration guidance. |
| Operational, visual, workflow | The user or operator effect, measured impact, failure modes. |
| Broad, generated, cross-cutting | The organizing principle, why the breadth is needed, and where review should start. |

Default form:

```markdown
<What changed and what effect it has.>

<Why this approach, risk, migration, or review focus matters, if not obvious.>
```

Lead with changed behavior and reviewer impact. Implementation detail comes after, if at all.

## 4. Reviewer aids

Add one only when it saves the reviewer from reconstructing something:

- a compact before/after for a changed contract
- a small Mermaid diagram for an async flow or state transition
- a screenshot for a visible UI change
- a rollout, risk, or review-order note

Introduce each aid with one sentence saying what to notice. Drop it when prose is clearer.

## 5. Leave out

- Default `Summary`, `Changes`, or `Test Plan` headings, and empty template sections.
- Routine validation ("ran lint, ran tests"). Mention validation only when it changes the risk picture.
- Pasted commands, CI logs, commit lists, or exhaustive file lists.
- Review history ("addressed feedback", "as discussed"). After follow-up commits, describe the PR as it now stands.
- Customer or organization names, emails, ticket contents, secrets, PII.
- Issue references you have not verified from the user, branch name, commits, or tracker. `Fixes #N` closes the issue; `Refs #N` only links it.
- Internal process vocabulary (task IDs, agent or prompt terms). Say what the code does. For `@spec` IDs, cite them only if the repo uses `docs/specs/`.

## 6. Create or update

```bash
gh pr create --draft --title '<title>' --body-file <tmpfile>
gh pr edit <number> --title '<title>' --body-file <tmpfile>
```

Open new PRs as drafts. Refresh title and body when follow-up commits change scope, approach, breaking behavior, risk, or migration. Skip the refresh for typo, formatting, and rename-only commits.

## Example

Small change:

```markdown
The settings panel now starts collapsed so it does not take sidebar space before it is needed. Expanding it keeps the saved preference behavior.
```

Breaking contract:

````markdown
Run logs now emit one record per chunk instead of one per run. Consumers that read top-level `findings` must iterate `chunk.findings`.

Before: `{"findings": [...]}`
After: `{"schemaVersion": 1, "chunk": {"index": 1, "findings": [...]}}`
````
