#!/bin/bash
# Run all install test scripts and report aggregate pass/fail.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

TESTS=(
  "${SCRIPT_DIR}/install-claude.test.sh"
  "${SCRIPT_DIR}/cc-others.test.sh"
  "${SCRIPT_DIR}/install-codex.test.sh"
  "${SCRIPT_DIR}/install-opencode.test.sh"
  "${SCRIPT_DIR}/config-env-override.test.sh"
  "${SCRIPT_DIR}/mode-branch-split.test.sh"
  "${SCRIPT_DIR}/debt-harvest.test.sh"
  "${SCRIPT_DIR}/session-mode.test.sh"
  "${SCRIPT_DIR}/instruction-adapters.test.sh"
  "${SCRIPT_DIR}/benchmarks.test.sh"
  "${SCRIPT_DIR}/detect-mode.test.sh"
  "${SCRIPT_DIR}/hook-toggles.test.sh"
  "${SCRIPT_DIR}/plan-next-task-roundtrip.test.sh"
  "${SCRIPT_DIR}/installer-safety.test.sh"
  "${SCRIPT_DIR}/hook-contract.test.sh"
  "${SCRIPT_DIR}/hook-block-drift.test.sh"
  "${SCRIPT_DIR}/critic-gate.test.sh"
  "${SCRIPT_DIR}/skill-loader.test.sh"
  "${SCRIPT_DIR}/setup-noninteractive.test.sh"
  "${SCRIPT_DIR}/bump-version.test.sh"
  "${SCRIPT_DIR}/release.test.sh"
  "${SCRIPT_DIR}/scan-skill.test.sh"
)

TOTAL_PASS=0
TOTAL_FAIL=0

# Manifest drift guard (R-1.6): fail the suite if any hand-maintained copy
# diverges from the canonical asset roots in scripts/lib/manifest.sh.
echo ""
echo "══ check-manifest.sh (drift guard) ═══════════════════════"
if bash "${SCRIPT_DIR}/../check-manifest.sh"; then
  echo "  [OK] check-manifest.sh"
else
  echo "  [FAIL] check-manifest.sh"
  ((TOTAL_FAIL++)) || true
fi

for test_script in "${TESTS[@]}"; do
  name="$(basename "$test_script")"
  echo ""
  echo "══ ${name} ══════════════════════════════════════════════"
  if bash "$test_script"; then
    echo "  [OK] ${name}"
  else
    echo "  [FAIL] ${name}"
    ((TOTAL_FAIL++)) || true
  fi
done

echo ""
echo "══ lint-skills.sh (nori-lint, report-only) ═══════════════"
bash "${SCRIPT_DIR}/../lint-skills.sh" | tail -3 || true

echo ""
echo "══ All tests complete ════════════════════════════════════"
if [[ "$TOTAL_FAIL" -eq 0 ]]; then
  echo "  All test suites passed."
  exit 0
else
  echo "  ${TOTAL_FAIL} test suite(s) failed."
  exit 1
fi
