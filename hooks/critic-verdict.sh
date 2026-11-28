#!/bin/bash
# critic-verdict — SubagentStop
# When the uncle-dev critic agent finishes, records its verdict for the current
# uncommitted work in .uncle-dev/critic-verdict. pre-commit-guard.sh reads it in
# the strict profile. The harness writes this file, not the session being gated,
# so the session cannot mark its own work as reviewed by skipping the critic.
#
# Marker format (two lines):
#   worktree=<worktree_hash at the moment the critic stopped>
#   verdict=<pass|blocking|no-diff|unknown>
#
# Where the report lives (observed on Claude Code 2.1.332): the SubagentStop
# payload carries no last_assistant_message for a subagent that reports through
# the SubagentHandback tool. The report is the `message` input of the last
# SubagentHandback call in agent_transcript_path. Read order: the payload field,
# then the transcript (handback message, else last text block).
#
# Fail closed: "pass" needs positive evidence (NO ISSUES FOUND, or contract
# lines none of which is blocking). Anything unparseable is "unknown", which the
# strict gate blocks on.

set -euo pipefail

# shellcheck source=lib/hook-contract.sh
source "${BASH_SOURCE%/*}/lib/hook-contract.sh"
# shellcheck source=lib/worktree-hash.sh
source "${BASH_SOURCE%/*}/lib/worktree-hash.sh"

hook_read_input

AGENT_TYPE=$(printf '%s' "$HOOK_INPUT" | jq -r '.agent_type // empty' 2>/dev/null || true)
case "$AGENT_TYPE" in
  uncle-dev-critic|*:uncle-dev-critic) ;;
  *) exit 0 ;;
esac

report_from_transcript() {  # $1 = agent transcript (JSONL)
  [ -f "$1" ] || return 0
  jq -rs '[ .[] | select(.type == "assistant") | .message.content[]?
            | if (.type == "tool_use" and .name == "SubagentHandback") then (.input.message // "")
              elif .type == "text" then .text
              else empty end ]
          | map(select(length > 0)) | last // ""' "$1" 2>/dev/null || true
}

REPORT=$(printf '%s' "$HOOK_INPUT" | jq -r '.last_assistant_message // empty' 2>/dev/null || true)
if [ -z "$REPORT" ]; then
  TRANSCRIPT=$(printf '%s' "$HOOK_INPUT" | jq -r '.agent_transcript_path // empty' 2>/dev/null || true)
  # The transcript is written asynchronously; give the final entry a moment to land.
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    REPORT=$(report_from_transcript "$TRANSCRIPT")
    [ -n "$REPORT" ] && break
    sleep 0.3
  done
fi

if printf '%s\n' "$REPORT" | grep -q '^[[:space:]]*NO DIFF PROVIDED'; then
  VERDICT="no-diff"
elif printf '%s\n' "$REPORT" | grep -qiE '^[[:space:]`*]*blocking[[:space:]*]*\|'; then
  VERDICT="blocking"
elif printf '%s\n' "$REPORT" | grep -q '^[[:space:]`]*NO ISSUES FOUND'; then
  VERDICT="pass"
elif printf '%s\n' "$REPORT" | grep -qiE '^[[:space:]`*]*(major|minor)[[:space:]*]*\|'; then
  VERDICT="pass"
else
  VERDICT="unknown"
fi

HASH=$(worktree_hash)
[ -n "$HASH" ] || exit 0

MARKER=$(worktree_marker)
mkdir -p "$(dirname "$MARKER")"
printf 'worktree=%s\nverdict=%s\n' "$HASH" "$VERDICT" > "$MARKER"
exit 0
