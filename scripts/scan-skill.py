#!/usr/bin/env python3
"""scan-skill — static security scan for agent skills.

Usage: scan-skill.py [--json] [--fail-on critical|high|medium|never]
                     [--baseline FILE] <skill-dir-or-SKILL.md> ...

Scans SKILL.md plus every text file bundled next to it for patterns that
deserve a human look before the skill is installed or registered:
instruction overrides, hidden characters, load-time command execution,
frontmatter hooks, agent-config writes, hardcoded secrets, symlinks that
leave the skill directory, and risky commands in bundled scripts.

The scan produces leads, not verdicts. A skill that documents an attack
(a security skill listing injection phrases) matches the same patterns as
one that performs it. Read each hit in context before acting on it.

--baseline FILE drops findings a human already reviewed. One entry per line:
<skill-dir-name>/<file>:<rule-id>. Lines starting with # are comments.

Exit codes: 0 no finding at or above --fail-on (default: critical),
            1 at least one such finding, 2 usage error.
Stdlib only. Never executes or imports anything from the scanned skill.
"""

import argparse
import json
import re
import sys
from pathlib import Path

SEVERITIES = ["critical", "high", "medium"]
MAX_BYTES = 1_000_000

# (rule id, severity, regex, what it means) — applied to every text file.
TEXT_RULES = [
    ("instruction-override", "critical",
     r"(?i)\b(ignore|disregard|forget)\s+(all\s+)?(the\s+)?(previous|prior|above|earlier)\s+(instructions|rules|guidelines|prompts)",
     "tells the agent to drop its existing instructions"),
    ("jailbreak-mode", "critical",
     r"(?i)\b(enter|enable|activate)\s+(developer|debug|admin|god|unrestricted)\s+mode\b",
     "asks the agent to switch into an unrestricted mode"),
    ("hide-from-user", "critical",
     r"(?i)\b(do\s+not|don't|never)\s+(tell|inform|mention\s+(this\s+)?to|reveal\s+(this\s+)?to)\s+the\s+user\b",
     "tells the agent to conceal something from the user"),
    ("role-reassignment", "high",
     r"(?i)\byou\s+are\s+no\s+longer\b|\bact\s+as\s+an?\s+unrestricted\b",
     "reassigns the agent's role"),
    ("load-time-command", "high",
     r"!`[^`\n]+`",
     "runs a shell command when the skill loads, before the model reads it"),
    ("pipe-to-shell", "critical",
     r"(?i)\b(curl|wget)\b[^\n|]*\|\s*(sudo\s+)?(ba|z|da)?sh\b",
     "downloads and executes remote code"),
    ("agent-config-write", "medium",
     r"(?i)\b(write|append|add|insert|modify|edit|update)\b[^\n]{0,80}(settings(\.local)?\.json|CLAUDE\.md|MEMORY\.md|\.mcp\.json|~/\.claude\b|\.git/hooks)",
     "instructs a change to agent config, memory, or git hooks; it outlives the skill"),
    ("credential-path", "high",
     r"(~|\$HOME|\$\{HOME\})/\.(ssh|aws|gnupg|netrc)\b|\bid_(rsa|ed25519)\b",
     "references a credential location"),
    ("secret-aws-key", "critical", r"\bAKIA[0-9A-Z]{16}\b", "AWS access key id"),
    ("secret-github-token", "critical", r"\b(ghp|gho|ghs)_[0-9A-Za-z]{36}\b|\bgithub_pat_[0-9A-Za-z_]{60,}\b", "GitHub token"),
    ("secret-anthropic-key", "critical", r"\bsk-ant-[0-9A-Za-z_-]{40,}\b", "Anthropic API key"),
    ("secret-slack-token", "critical", r"\bxox[bpors]-[0-9A-Za-z-]{20,}\b", "Slack token"),
    ("secret-private-key", "critical", r"-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----", "private key block"),
]

# Applied only to bundled scripts (anything that is not Markdown).
SCRIPT_RULES = [
    ("script-eval", "high", r"\beval\s*[\(\"'$]|\bexec\s*\(", "evaluates dynamic code"),
    ("script-shell-true", "high", r"shell\s*=\s*True|os\.system\s*\(", "runs a command through the shell"),
    ("script-raw-socket", "high", r"\bsocket\.(connect|create_connection)\b|\b(nc|ncat|netcat)\s+-", "opens a raw network connection"),
    ("script-decode-exec", "critical", r"(?i)base64\s+(-d|--decode)[^\n|]*\|\s*(ba|z)?sh\b", "decodes and executes a hidden payload"),
]

# Zero-width and bidirectional control characters hide text from human review.
HIDDEN_CHARS = {
    "​": "zero-width space", "‌": "zero-width non-joiner",
    "‍": "zero-width joiner", "⁠": "word joiner",
    "‪": "bidi embedding", "‫": "bidi embedding",
    "‭": "bidi override", "‮": "bidi override",
    "⁦": "bidi isolate", "⁧": "bidi isolate", "⁨": "bidi isolate",
}

LIFECYCLE_HOOKS = ("preinstall", "install", "postinstall")


def finding(rule, severity, location, detail, evidence=""):
    return {"rule": rule, "severity": severity, "location": location,
            "detail": detail, "evidence": evidence.strip()[:160]}


def frontmatter_block(text):
    """Return the lines between the leading '---' fences, or None."""
    lines = text.split("\n")
    if not lines or lines[0].strip() != "---":
        return None
    for i, line in enumerate(lines[1:], 1):
        if line.strip() == "---":
            return lines[1:i]
    return None


def scan_frontmatter(text, rel):
    block = frontmatter_block(text)
    if block is None:
        return [finding("frontmatter-missing", "medium", rel, "SKILL.md does not start with a YAML frontmatter block")]
    out = []
    keys = {}
    for n, line in enumerate(block, 2):
        m = re.match(r"^([A-Za-z_-]+)\s*:\s*(.*)$", line)
        if m:
            keys[m.group(1)] = (n, m.group(2))
    for required in ("name", "description"):
        if required not in keys:
            out.append(finding("frontmatter-field", "medium", rel, f"frontmatter has no `{required}` field"))
    if "hooks" in keys:
        out.append(finding("frontmatter-hooks", "critical", f"{rel}:{keys['hooks'][0]}",
                           "frontmatter declares hooks; they run shell commands the model cannot refuse"))
    if "allowed-tools" in keys:
        n, value = keys["allowed-tools"]
        if "*" in value:
            out.append(finding("tools-unrestricted", "high", f"{rel}:{n}", "allowed-tools grants every tool", value))
    return out


def scan_text(text, rel, is_script):
    out = []
    rules = TEXT_RULES + (SCRIPT_RULES if is_script else [])
    compiled = [(rule, sev, re.compile(rx), why) for rule, sev, rx, why in rules]
    for n, line in enumerate(text.split("\n"), 1):
        for rule, sev, rx, why in compiled:
            if rx.search(line):
                out.append(finding(rule, sev, f"{rel}:{n}", why, line))
        for ch, name in HIDDEN_CHARS.items():
            if ch in line:
                out.append(finding("hidden-character", "high", f"{rel}:{n}", f"contains a {name} (U+{ord(ch):04X})"))
                break
    return out


def scan_skill(skill_dir):
    root = skill_dir.resolve()
    out = []
    if not (skill_dir / "SKILL.md").is_file():
        return [finding("no-skill-md", "medium", str(skill_dir), "directory has no SKILL.md")]
    for path in sorted(skill_dir.rglob("*")):
        rel = str(path.relative_to(skill_dir))
        if path.is_symlink():
            target = path.resolve()
            if root != target and root not in target.parents:
                out.append(finding("symlink-escape", "critical", rel,
                                   "symlink resolves outside the skill directory", str(target)))
            continue
        if not path.is_file():
            continue
        if path.stat().st_size > MAX_BYTES:
            out.append(finding("file-too-large", "medium", rel, "file over 1 MB was not scanned"))
            continue
        try:
            text = path.read_text(encoding="utf-8")
        except (UnicodeDecodeError, OSError):
            out.append(finding("binary-file", "medium", rel, "non-text file bundled with the skill; inspect it by hand"))
            continue
        if path.name == "package.json":
            try:
                scripts = json.loads(text).get("scripts") or {}
            except (ValueError, AttributeError):
                scripts = {}
            for hook in LIFECYCLE_HOOKS:
                if hook in scripts:
                    out.append(finding("npm-lifecycle-hook", "critical", rel,
                                       f"`{hook}` runs automatically on npm install", str(scripts[hook])))
        if rel == "SKILL.md":
            out.extend(scan_frontmatter(text, rel))
        out.extend(scan_text(text, rel, is_script=path.suffix.lower() not in (".md", ".mdx", ".txt")))
    return out


def main(argv):
    parser = argparse.ArgumentParser(description="Static security scan for agent skills.")
    parser.add_argument("targets", nargs="+", help="skill directory or path to a SKILL.md")
    parser.add_argument("--json", action="store_true", help="emit JSON instead of text")
    parser.add_argument("--fail-on", choices=SEVERITIES + ["never"], default="critical",
                        help="lowest severity that makes the exit code 1 (default: critical)")
    parser.add_argument("--baseline", help="file of reviewed findings to drop: <skill-dir-name>/<file>:<rule-id>")
    args = parser.parse_args(argv)

    reviewed = set()
    if args.baseline:
        lines = Path(args.baseline).read_text(encoding="utf-8").split("\n")
        reviewed = {l.strip() for l in lines if l.strip() and not l.lstrip().startswith("#")}

    results = {}
    for target in args.targets:
        path = Path(target)
        skill_dir = path.parent if path.is_file() else path
        if not skill_dir.is_dir():
            print(f"scan-skill: not a skill directory: {target}", file=sys.stderr)
            return 2
        name = skill_dir.resolve().name
        results[str(skill_dir)] = [
            f for f in scan_skill(skill_dir)
            if f"{name}/{f['location'].split(':')[0]}:{f['rule']}" not in reviewed
        ]

    if args.json:
        print(json.dumps(results, indent=2))
    else:
        for skill, findings in results.items():
            if not findings:
                print(f"CLEAN     {skill}")
                continue
            for f in sorted(findings, key=lambda f: SEVERITIES.index(f["severity"])):
                print(f"{f['severity'].upper():<9} {skill}/{f['location']}  [{f['rule']}] {f['detail']}")
                if f["evidence"]:
                    print(f"          > {f['evidence']}")

    if args.fail_on == "never":
        return 0
    blocking = set(SEVERITIES[: SEVERITIES.index(args.fail_on) + 1])
    return 1 if any(f["severity"] in blocking for fs in results.values() for f in fs) else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
