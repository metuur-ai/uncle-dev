#!/bin/bash
# Tests for the critic gate: hooks/critic-verdict.sh (SubagentStop) records the
# critic's verdict for the current worktree; hooks/pre-commit-guard.sh blocks a
# commit in the strict profile unless that verdict is "pass" for the same state.
#
# macOS bash 3.2 compatible: no declare -A, no mapfile.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
VERDICT_HOOK="${REPO_ROOT}/hooks/critic-verdict.sh"
GUARD_HOOK="${REPO_ROOT}/hooks/pre-commit-guard.sh"

PASS=0; FAIL=0
ok()   { echo "  PASS: $*"; PASS=$((PASS + 1)); }
fail() { echo "  FAIL: $*"; FAIL=$((FAIL + 1)); }

echo "── Critic gate: critic-verdict.sh + pre-commit-guard.sh ─────"

command -v jq >/dev/null 2>&1 || { echo "  SKIP: jq not installed"; exit 0; }

TMP_PROJ="$(mktemp -d)"
trap 'rm -rf "${TMP_PROJ}"' EXIT
cd "${TMP_PROJ}" || exit 1
git init -q .
git config user.email t@example.com
git config user.name t
printf 'def add(a, b):\n    return a + b\n' > calc.py
git add calc.py
git commit -q -m "initial calculator module"

export CLAUDE_PLUGIN_ROOT="${REPO_ROOT}"

COMMIT_PAYLOAD='{"tool_name":"Bash","tool_input":{"command":"git commit -m \"add subtract function\""}}'

critic_says() {  # $1 = agent_type, $2 = last_assistant_message
  jq -n --arg t "$1" --arg m "$2" \
    '{hook_event_name:"SubagentStop", agent_type:$t, last_assistant_message:$m}' \
    | bash "${VERDICT_HOOK}" >/dev/null 2>&1
}

guard() {  # $1 = profile; sets GUARD_RC and GUARD_ERR
  GUARD_ERR=$(printf '%s' "${COMMIT_PAYLOAD}" \
    | UNCLE_DEV_PREFERENCES_EXECUTION_PROFILE="$1" bash "${GUARD_HOOK}" 2>&1 >/dev/null)
  GUARD_RC=$?
}

printf 'def sub(a, b):\n    return a - b\n' >> calc.py

# 1. strict, no verdict -> block
guard strict
if [ "${GUARD_RC}" -eq 2 ] && printf '%s' "${GUARD_ERR}" | grep -q "No critic verdict"; then
  ok "strict blocks when the critic never ran"
else fail "strict without verdict: rc=${GUARD_RC} err=${GUARD_ERR}"; fi

# 2. balanced, no verdict -> allow
guard balanced
[ "${GUARD_RC}" -eq 0 ] && ok "balanced does not require the critic" || fail "balanced rc=${GUARD_RC}"

# 3. a different agent stopping writes no marker
critic_says "uncle-dev:code-reviewer" "blocking | calc.py:3 | wrong"
[ ! -f .uncle-dev/critic-verdict ] && ok "non-critic agents are ignored" || fail "marker written for code-reviewer"

# 4. critic passes -> strict allows
critic_says "uncle-dev:uncle-dev-critic" "NO ISSUES FOUND"
grep -q '^verdict=pass$' .uncle-dev/critic-verdict 2>/dev/null && ok "pass verdict recorded" || fail "pass not recorded"
guard strict
[ "${GUARD_RC}" -eq 0 ] && ok "strict allows a passed, unchanged worktree" || fail "strict after pass: rc=${GUARD_RC} err=${GUARD_ERR}"

# 5. staging after the review does not invalidate it
git add calc.py
guard strict
[ "${GUARD_RC}" -eq 0 ] && ok "git add after the critic keeps the verdict valid" || fail "staging invalidated verdict: ${GUARD_ERR}"

# 6. any further edit invalidates the verdict
printf '# note\n' >> calc.py
guard strict
if [ "${GUARD_RC}" -eq 2 ] && printf '%s' "${GUARD_ERR}" | grep -q "differ from what the critic"; then
  ok "edits after the critic require a re-run"
else fail "edit after pass: rc=${GUARD_RC} err=${GUARD_ERR}"; fi

# 7. a new untracked file also invalidates it
critic_says "uncle-dev-critic" "minor | calc.py:4 | comment adds nothing"
printf 'x = 1\n' > extra.py
guard strict
[ "${GUARD_RC}" -eq 2 ] && ok "new untracked file requires a re-run" || fail "untracked file ignored: rc=${GUARD_RC}"

# 8. blocking verdict -> strict blocks
critic_says "uncle-dev:uncle-dev-critic" "blocking | calc.py:3 | sub returns b - a for negative input
minor | calc.py:4 | stray comment"
grep -q '^verdict=blocking$' .uncle-dev/critic-verdict && ok "blocking verdict recorded" || fail "blocking not recorded"
guard strict
if [ "${GUARD_RC}" -eq 2 ] && printf '%s' "${GUARD_ERR}" | grep -q "blocking issues"; then
  ok "strict blocks on a blocking verdict"
else fail "blocking verdict: rc=${GUARD_RC} err=${GUARD_ERR}"; fi

# 9. critic received no diff -> strict blocks
critic_says "uncle-dev:uncle-dev-critic" "NO DIFF PROVIDED"
guard strict
if [ "${GUARD_RC}" -eq 2 ] && printf '%s' "${GUARD_ERR}" | grep -q "did not receive a diff"; then
  ok "strict blocks when the critic had no diff"
else fail "no-diff verdict: rc=${GUARD_RC} err=${GUARD_ERR}"; fi

# 10. writing the marker itself never changes the fingerprint
critic_says "uncle-dev:uncle-dev-critic" "NO ISSUES FOUND"
guard strict
[ "${GUARD_RC}" -eq 0 ] && ok "marker under .uncle-dev/ is excluded from the fingerprint" || fail "marker changed hash: ${GUARD_ERR}"

# Real payload shape (Claude Code 2.1.332): no last_assistant_message; the report
# is the SubagentHandback message in agent_transcript_path. Transcripts live
# outside the repo, as they do in ~/.claude/projects.
TRANSCRIPTS="$(mktemp -d)"
handback_transcript() {  # $1 = file, $2 = handback message
  {
    jq -cn '{type:"assistant", message:{content:[{type:"tool_use", name:"Read", input:{file_path:"calc.py"}}]}}'
    jq -cn --arg m "$2" '{type:"assistant", message:{content:[{type:"tool_use", name:"SubagentHandback", input:{message:$m}}]}}'
    jq -cn '{type:"user", message:{content:[{type:"tool_result", content:"Report delivered to your caller."}]}}'
  } > "$1"
}
critic_stops_with_transcript() {  # $1 = transcript path
  jq -n --arg p "$1" \
    '{hook_event_name:"SubagentStop", agent_type:"uncle-dev:uncle-dev-critic", agent_transcript_path:$p}' \
    | bash "${VERDICT_HOOK}" >/dev/null 2>&1
}

# 11. blocking report delivered by handback -> blocking (the bug the e2e run found)
handback_transcript "${TRANSCRIPTS}/t1.jsonl" "blocking | calc.py:3 | sub is wrong
minor | calc.py:4 | stray comment"
critic_stops_with_transcript "${TRANSCRIPTS}/t1.jsonl"
grep -q '^verdict=blocking$' .uncle-dev/critic-verdict && ok "handback report in transcript is read (blocking)" \
  || fail "handback blocking read as: $(cat .uncle-dev/critic-verdict)"

# 12. clean report by handback -> pass
handback_transcript "${TRANSCRIPTS}/t2.jsonl" "NO ISSUES FOUND"
critic_stops_with_transcript "${TRANSCRIPTS}/t2.jsonl"
grep -q '^verdict=pass$' .uncle-dev/critic-verdict && ok "handback report in transcript is read (pass)" \
  || fail "handback pass read as: $(cat .uncle-dev/critic-verdict)"

# 13. no readable report -> unknown, and strict blocks (fail closed)
printf '' > "${TRANSCRIPTS}/t3.jsonl"
critic_stops_with_transcript "${TRANSCRIPTS}/t3.jsonl"
grep -q '^verdict=unknown$' .uncle-dev/critic-verdict && ok "unreadable report is recorded as unknown" \
  || fail "empty report read as: $(cat .uncle-dev/critic-verdict)"
guard strict
if [ "${GUARD_RC}" -eq 2 ] && printf '%s' "${GUARD_ERR}" | grep -q "could not be read"; then
  ok "strict blocks on an unknown verdict"
else fail "unknown verdict: rc=${GUARD_RC} err=${GUARD_ERR}"; fi

# 14. prose with no contract lines -> unknown, never pass
critic_says "uncle-dev:uncle-dev-critic" "Looks fine to me overall."
grep -q '^verdict=unknown$' .uncle-dev/critic-verdict && ok "prose without contract lines is not a pass" \
  || fail "prose read as: $(cat .uncle-dev/critic-verdict)"
rm -rf "${TRANSCRIPTS}"

echo ""
echo "── Result ────────────────────────────────────────────────"
echo "  PASS: ${PASS}  FAIL: ${FAIL}"
[ "${FAIL}" -eq 0 ]
