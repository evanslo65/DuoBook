"""Rebuild or check the two views of DuoBook's approved design register."""
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent


def render(data):
    records = data["decisions"]
    ids = [f"Q{i}" for i in range(1, 456)]
    if [r["id"] for r in records] != ids:
        raise ValueError("Expected ordered Q1 through Q455 exactly once")
    header = f'DuoBook specification v{data["version"]} · Generated from [requirements.json](requirements.json) with [generate.py](generate.py).\n'
    requirements = ["# Requirements", header, "Each line is an approved design criterion. Later decisions govern delivery timing. See [traceability](TRACEABILITY.md) for ownership and verification.\n"]
    trace = ["# Requirements traceability", header, "Milestones are planning assignments for the first applicable work. See [release scope](ROADMAP.md) for partial deliveries. Evidence stays empty until verified.\n"]
    for index, (title, last) in enumerate(data["sections"]):
        first = 1 if not index else data["sections"][index-1][1] + 1
        heading = f"\n## {title} · Q{first}–Q{last}\n"
        requirements.append(heading)
        trace.extend([heading, "| Decision | Target | Owner | Verification | State | Evidence |", "|---|---|---|---|---|---|"])
        for r in records[first-1:last]:
            for key in ("id","criterion","target","owner","verification","state","status"):
                if not r[key] or "|" in r[key] or "\n" in r[key]:
                    raise ValueError((r["id"],key))
            q = r["id"]
            refs = r.get("qualifiedBy", [])
            if any(x not in ids or x == q for x in refs):
                raise ValueError(q)
            note = " · See " + ", ".join(f"[{x}](#{x.lower()})" for x in refs) if refs else ""
            requirements.append(f'### {q}\n\n{r["criterion"]}. {r["status"]}{note}\n')
            evidence = ", ".join(r["evidence"]) or "—"
            trace.append(f'| [{q}](REQUIREMENTS.md#{q.lower()}) | {r["target"]} | {r["owner"]} | {r["verification"]} | {r["state"]} | {evidence} |')
    return {"REQUIREMENTS.md": requirements, "TRACEABILITY.md": trace}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    data = json.loads((ROOT / "requirements.json").read_text(encoding="utf-8"))
    for file, lines in render(data).items():
        path = ROOT / file
        content = "\n".join(lines).rstrip() + "\n"
        if args.check:
            if path.read_text(encoding="utf-8") != content:
                raise SystemExit(f"Stale view: {file}")
        else:
            path.write_text(content, encoding="utf-8")
    print("455 ordered decisions and both views checked." if args.check else "Generated both views.")
