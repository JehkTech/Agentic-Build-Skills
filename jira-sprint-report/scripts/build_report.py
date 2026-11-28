#!/usr/bin/env python3
"""
Builds the categorized sprint report from a raw Jira issues JSON dump.

Input:  a JSON file containing a list of issue dicts, each with:
    key, summary, issuetype, priority, status, created, duedate
    (assignee is intentionally NOT required/used -- report is anonymized)

Output:
    report_data.json  -- structured, sorted data (for docx generation)
    report.md         -- the markdown report

Usage:
    python3 build_report.py issues.json --sprint-name "Sprint 24" \
        --sprint-window "Aug 11 - Aug 24" --outdir ./out
"""
import json
import argparse
import sys
from datetime import datetime, date

# Status buckets we report on. Anything else (e.g. "Done") is only counted,
# never itemized.
DETAIL_STATUSES = ["QA Testing", "In Progress"]
COUNT_ONLY_STATUS = "To-Do"
EXCLUDED_STATUS = "Done"

PRIORITY_RANK = {"Highest": 0, "High": 1, "Medium": 2, "Low": 3, "Lowest": 4}

ISSUE_TYPE_ORDER = ["Bug", "Feature", "Task", "Request"]


def priority_sort_key(issue):
    p_rank = PRIORITY_RANK.get(issue.get("priority") or "", 99)
    due = issue.get("duedate")
    if due:
        try:
            due_key = datetime.strptime(due[:10], "%Y-%m-%d").date()
        except ValueError:
            due_key = date.max
    else:
        due_key = date.max  # no due date sorts last within its priority
    return (p_rank, due_key)


def fmt_date(d):
    if not d:
        return "—"
    try:
        return datetime.strptime(d[:10], "%Y-%m-%d").date().strftime("%b %d, %Y")
    except ValueError:
        return d[:10]


def load_issues(path):
    with open(path) as f:
        raw = json.load(f)
    # allow either {"issues":[...]} (raw Jira shape) or a flat list
    if isinstance(raw, dict) and "issues" in raw:
        items = raw["issues"]
        norm = []
        for i in items:
            f = i["fields"]
            norm.append({
                "key": i["key"],
                "summary": f["summary"],
                "issuetype": f["issuetype"]["name"],
                "priority": (f.get("priority") or {}).get("name"),
                "status": f["status"]["name"],
                "created": f.get("created"),
                "duedate": f.get("duedate"),
            })
        return norm
    return raw


def build(issues):
    buckets = {s: [] for s in DETAIL_STATUSES}
    todo_counts = {}   # issuetype -> {priority: n}
    done_count = 0
    other_statuses = {}

    for issue in issues:
        status = issue["status"]
        if status in DETAIL_STATUSES:
            buckets[status].append(issue)
        elif status == COUNT_ONLY_STATUS:
            it = issue["issuetype"]
            pr = issue.get("priority") or "Unset"
            todo_counts.setdefault(it, {})
            todo_counts[it][pr] = todo_counts[it].get(pr, 0) + 1
        elif status == EXCLUDED_STATUS:
            done_count += 1
        else:
            other_statuses[status] = other_statuses.get(status, 0) + 1

    # sort + group detail buckets by issue type
    grouped_detail = {}
    for status, items in buckets.items():
        items_sorted = sorted(items, key=priority_sort_key)
        by_type = {}
        for it in items_sorted:
            by_type.setdefault(it["issuetype"], []).append(it)
        # order issue types consistently, unknowns appended at the end
        ordered = {t: by_type[t] for t in ISSUE_TYPE_ORDER if t in by_type}
        for t in by_type:
            if t not in ordered:
                ordered[t] = by_type[t]
        grouped_detail[status] = ordered

    todo_total = sum(sum(p.values()) for p in todo_counts.values())

    return {
        "detail": grouped_detail,
        "todo_counts": todo_counts,
        "todo_total": todo_total,
        "done_count": done_count,
        "other_statuses": other_statuses,
        "counts": {s: len(buckets[s]) for s in DETAIL_STATUSES},
    }


def render_markdown(data, sprint_name, sprint_window, generated_at):
    lines = []
    lines.append(f"# Sprint Report — {sprint_name}")
    lines.append("")
    lines.append(f"**Generated:** {generated_at}  ")
    if sprint_window:
        lines.append(f"**Sprint window:** {sprint_window}  ")
    lines.append("")
    lines.append("## Summary")
    lines.append("")
    lines.append(f"- 🧪 **QA Testing** (needs your testing): {data['counts']['QA Testing']}")
    lines.append(f"- 🔧 **In Progress** (watch list): {data['counts']['In Progress']}")
    lines.append(f"- 📋 **To-Do** (not started): {data['todo_total']}")
    lines.append(f"- ✅ **Done:** {data['done_count']}")
    lines.append("")

    def render_detail_section(title, emoji, status_key):
        lines.append(f"## {emoji} {title}")
        lines.append("")
        by_type = data["detail"].get(status_key, {})
        if not by_type:
            lines.append("_Nothing here right now._")
            lines.append("")
            return
        lines.append("Sorted by priority (Highest → Lowest), then soonest due date.")
        lines.append("")
        for itype, items in by_type.items():
            lines.append(f"### {itype} ({len(items)})")
            lines.append("")
            lines.append("| Key | Summary | Priority | Created | Due |")
            lines.append("|---|---|---|---|---|")
            for i in items:
                summary = i["summary"].replace("|", "\\|")
                lines.append(
                    f"| {i['key']} | {summary} | {i.get('priority') or '—'} "
                    f"| {fmt_date(i.get('created'))} | {fmt_date(i.get('duedate'))} |"
                )
            lines.append("")

    render_detail_section("QA Testing — Ready for your testing", "🧪", "QA Testing")
    render_detail_section("In Progress — Watch list", "🔧", "In Progress")

    lines.append("## 📋 To-Do — Not started (lowest priority for now)")
    lines.append("")
    if data["todo_total"] == 0:
        lines.append("_Nothing in To-Do._")
    else:
        lines.append("Counts only — no individual items listed.")
        lines.append("")
        lines.append("| Type | Highest | High | Medium | Low | Lowest | Total |")
        lines.append("|---|---|---|---|---|---|---|")
        for itype in ISSUE_TYPE_ORDER:
            if itype not in data["todo_counts"]:
                continue
            pr = data["todo_counts"][itype]
            row = [str(pr.get(p, 0) if p != "Unset" else 0) for p in
                   ["Highest", "High", "Medium", "Low", "Lowest"]]
            total = sum(pr.values())
            row_str = " | ".join(row)
            lines.append(f"| {itype} | {row_str} | {total} |")
        lines.append("")
        lines.append(f"**Total To-Do: {data['todo_total']}**")
    lines.append("")

    lines.append("---")
    lines.append(f"_✅ {data['done_count']} issue(s) completed this sprint (not itemized)._")
    if data["other_statuses"]:
        extra = ", ".join(f"{k}: {v}" for k, v in data["other_statuses"].items())
        lines.append(f"_Other statuses seen and excluded from this report: {extra}._")
    lines.append("")
    lines.append("_This report is anonymized — no assignee names are included._")

    return "\n".join(lines)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("issues_json")
    ap.add_argument("--sprint-name", default="Current Sprint")
    ap.add_argument("--sprint-window", default="")
    ap.add_argument("--outdir", default=".")
    args = ap.parse_args()

    issues = load_issues(args.issues_json)
    data = build(issues)
    generated_at = datetime.now().strftime("%b %d, %Y %I:%M %p")

    import os
    os.makedirs(args.outdir, exist_ok=True)

    with open(os.path.join(args.outdir, "report_data.json"), "w") as f:
        json.dump({
            "data": data,
            "sprint_name": args.sprint_name,
            "sprint_window": args.sprint_window,
            "generated_at": generated_at,
        }, f, indent=2, default=str)

    md = render_markdown(data, args.sprint_name, args.sprint_window, generated_at)
    with open(os.path.join(args.outdir, "report.md"), "w") as f:
        f.write(md)

    print(f"Wrote {args.outdir}/report.md and {args.outdir}/report_data.json", file=sys.stderr)


if __name__ == "__main__":
    main()
