#!/bin/bash
# hooks/lib/worktree-hash.sh — fingerprint of the uncommitted work in a repo.
#
# Shared by critic-verdict.sh (records the hash the critic reviewed) and
# pre-commit-guard.sh (checks the commit is for that same state). Both must use
# this one function, or the hashes will never match.
#
# Covers tracked changes against HEAD (staged and unstaged) plus untracked,
# non-ignored files, so a later `git add` does not change the fingerprint.
# Excludes .uncle-dev/ and .devlocal/: the verdict marker and saved review
# diffs live there, and writing them must not invalidate the verdict.
#
# macOS bash 3.2 compatible.

_wt_sha() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum | awk '{print $1}'
  else
    shasum -a 256 | awk '{print $1}'
  fi
}

# worktree_hash — prints the fingerprint, or nothing outside a git work tree.
worktree_hash() {
  git rev-parse --is-inside-work-tree >/dev/null 2>&1 || return 0
  (
  cd "$(git rev-parse --show-toplevel)" || exit 0
  {
    git rev-parse HEAD 2>/dev/null || echo "no-head"
    git diff HEAD -- . ':(exclude).uncle-dev' ':(exclude).devlocal' 2>/dev/null \
      || git diff --cached -- . ':(exclude).uncle-dev' ':(exclude).devlocal' 2>/dev/null
    git ls-files --others --exclude-standard -z -- . ':(exclude).uncle-dev' ':(exclude).devlocal' 2>/dev/null \
      | while IFS= read -r -d '' f; do
          printf 'untracked %s\n' "$f"
          cat "$f" 2>/dev/null
        done
  } | _wt_sha
  )
}

# worktree_marker — path of the critic verdict marker at the repo root.
worktree_marker() {
  printf '%s/.uncle-dev/critic-verdict\n' "$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
}
