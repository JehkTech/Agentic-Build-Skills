---
name: jira-sprint-report
description: "[reporting-and-tooling] Generates a daily Jira sprint status report for a personal assistant (PA) workflow — pulls the current sprint's issues, sorts QA Testing and In Progress items by priority then due date with full detail (no assignee names), and rolls up To-Do items into counts only. Outputs a markdown report and a professional Word (.docx) doc, and can email both to configured recipients. Use this whenever the user asks for a sprint status report, daily standup report, 'what's in QA/in progress/to-do', a Jira PA report, or wants this run on a recurring schedule (e.g. 'every weekday at 8am')."
---

# Jira Sprint Report (PA workflow)

Produces a daily/on-demand sprint status report from Jira, tailored for a
personal-assistant-style routine: what needs the user's attention right now
(QA Testing), what to keep an eye on (In Progress), and what's not worth
detailed attention yet (To-Do — shown only as counts).

## Report design (do not deviate without asking)

- **QA Testing** — full detail (this is what the user needs to test).
- **In Progress** — full detail (this is what the user is watching).
- **To-Do** — **counts only**, broken down by issue type × priority. No
  individual issues, no titles. This section is intentionally low-detail
  because it's the lowest priority until something moves.
- **Done** — a single count, no itemization. Context only.
- **Never include assignee names anywhere in the report.** It's anonymized
  by design.
- Detail rows always show: **Key, Summary, Priority, Created date, Due
  date** — nothing else (no assignee, no story points, etc.) unless the
  user asks for more fields.
- Sort order within every detailed section: **priority (Highest → Lowest),
  then soonest due date** (issues with no due date sort last within their
  priority tier).
- Group detail sections by issue type in this order when present: **Bug,
  Feature, Task, Request** (skip empty groups).

## Step 1 — Find the project and active sprint

If the target Jira project isn't already known from context or a config
below, ask the user once, or list projects with `getVisibleJiraProjects`
and pick the one that's a Scrum/software project with an active sprint.

Query the current sprint's issues:

```
project = <PROJECT_KEY> AND sprint in openSprints() ORDER BY priority DESC
```

Request these fields explicitly: `summary, status, issuetype, priority,
created, duedate` (assignee is not needed — do not request or use it).

If the result is large, it may get stored to a file rather than returned
inline — that's fine, read it from disk.

## Step 2 — Normalize into issues.json

Convert the raw Jira result into a flat JSON array (or keep the raw
`{"issues": [...]}` shape — the script below accepts either) with these
per-issue fields: `key, summary, issuetype, priority, status, created,
duedate`. Save it to a working file, e.g. `issues.json`.

## Step 3 — Build the report (deterministic — always use the script)

Do not hand-tally priorities or sort issues yourself — use the bundled
script so sorting/grouping/counting is consistent every run:

```bash
python3 scripts/build_report.py issues.json \
  --sprint-name "<Sprint Name>" \
  --sprint-window "<start> – <end>"   `# optional, omit if unknown` \
  --outdir ./out
```

This writes `out/report.md` and `out/report_data.json`.

## Step 4 — Build the Word doc

```bash
node scripts/build_docx.js out/report_data.json out/Sprint_Report.docx
```

Then **verify it visually** before presenting (per the docx skill):

```bash
python /mnt/skills/public/docx/scripts/office/soffice.py --headless --convert-to pdf out/Sprint_Report.docx
pdftoppm -jpeg -r 100 out/Sprint_Report.pdf out/page
```
View the resulting `out/page-*.jpg` files. Regenerate if anything looks
wrong (overflowing tables, missing sections).

## Step 5 — Deliver

- Copy `out/report.md` and `out/Sprint_Report.docx` to
  `/mnt/user-data/outputs/` (use a dated filename, e.g.
  `Sprint_Report_2026-08-16.docx`) and present both files.
- If this run is part of the scheduled/emailed routine (see
  `references/scheduling-and-email-setup.md`), also send both files (or
  just the docx) to the recipients listed in `references/email-recipients.md`,
  using whatever email-sending tool/connector is connected in this session
  (e.g. Gmail). If no email tool is connected, say so plainly and just
  deliver the files instead of silently skipping the email step.

## Reference files

- `references/scheduling-and-email-setup.md` — how to set this up as a
  recurring routine with email delivery, and current platform constraints.
- `references/email-recipients.md` — where the user's two recipient
  addresses live. Read this before attempting to send email; if it still
  contains placeholders, ask the user for the real addresses rather than
  guessing or skipping silently.
