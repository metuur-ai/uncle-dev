#!/usr/bin/env python3
"""Build the trigger-collision eval from cases.json and the live descriptions.

Usage:
  build.py --check          validate cases.json offline (no API call)
  build.py                  print a promptfoo config (JSON) to stdout

Each group in cases.json names skills or agents whose descriptions compete for
the same requests. A case is a user request plus the name that should fire
("none" when no candidate should). The descriptions are read from the
candidates' frontmatter at build time, so the eval always tests the text that
ships.

The model id matches the one pinned in ../promptfooconfig.yaml.
"""

import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent.parent
MODEL = "anthropic:messages:claude-sonnet-4-6"

PROMPT = (
    "You route a user request to at most one skill. Below are the available skills "
    "as `name: description`.\n\n{{skills}}\n\nUser request: {{query}}\n\n"
    "Answer with exactly one skill name from the list, or `none` if no skill "
    "applies. Output the name only."
)


def frontmatter(path):
    """Return (name, description) from a file's YAML frontmatter."""
    lines = path.read_text(encoding="utf-8").split("\n")
    if lines[0].strip() != "---":
        raise ValueError(f"{path}: no frontmatter")
    end = lines.index("---", 1)
    fields, key = {}, None
    for line in lines[1:end]:
        m = re.match(r"^([A-Za-z_-]+):\s*(.*)$", line)
        if m:
            key = m.group(1)
            value = m.group(2).strip()
            fields[key] = "" if value in (">", "|", ">-", "|-") else value
        elif key and line.startswith((" ", "\t")):
            fields[key] = (fields[key] + " " + line.strip()).strip()
    if not fields.get("name") or not fields.get("description"):
        raise ValueError(f"{path}: frontmatter needs name and description")
    return fields["name"], fields["description"]


def load():
    """Return [(group, {name: description}, cases)] and a list of problems."""
    data = json.loads((HERE / "cases.json").read_text(encoding="utf-8"))
    groups, problems = [], []
    for group in data["groups"]:
        names = {}
        for rel in group["candidates"]:
            path = REPO / rel
            if not path.is_file():
                problems.append(f"{group['name']}: candidate not found: {rel}")
                continue
            name, description = frontmatter(path)
            names[name] = description
        expected = [c["expect"] for c in group["cases"]]
        for e in expected:
            if e != "none" and e not in names:
                problems.append(f"{group['name']}: expect '{e}' is not a candidate")
        for name in names:
            if name not in expected:
                problems.append(f"{group['name']}: no should-trigger case for '{name}'")
        if "none" not in expected:
            problems.append(f"{group['name']}: no should-not-trigger case (expect: none)")
        groups.append((group["name"], names, group["cases"]))
    return groups, problems


def config(groups):
    tests = []
    for group, names, cases in groups:
        skills = "\n".join(f"- {n}: {d}" for n, d in sorted(names.items()))
        for case in cases:
            wrong = [n for n in sorted(names) if n != case["expect"]]
            tests.append({
                "description": f"{group}: {case['expect']}",
                "vars": {"skills": skills, "query": case["query"]},
                "assert": [{"type": "icontains", "value": case["expect"]}]
                + [{"type": "not-icontains", "value": n} for n in wrong],
            })
    return {
        "description": "uncle-dev trigger collisions: which description fires for a request",
        "prompts": [PROMPT],
        "providers": [{"id": MODEL, "config": {"temperature": 0, "max_tokens": 30}}],
        "tests": tests,
    }


def main(argv):
    groups, problems = load()
    if problems:
        print("\n".join(problems), file=sys.stderr)
        return 1
    if "--check" in argv:
        total = sum(len(cases) for _, _, cases in groups)
        print(f"ok: {len(groups)} groups, {total} cases")
        return 0
    print(json.dumps(config(groups), indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
