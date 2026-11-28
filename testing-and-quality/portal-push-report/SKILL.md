---
name: portal-push-report
description: >-
  [testing-and-quality] Explain, locate, or manually regenerate CI-triggered markdown reports across two sibling E2E
  repos — the pr-report/push-report workflows, each repo's nightly, each repo's own reports/
  folder, the shared naming convention, and how to read or re-run the report generator locally.
  Use when the user asks about push/PR/smoke/nightly reports, wants the latest report
  summarized, wants one regenerated without waiting for CI, asks which workflow covers which
  environment, or is setting up the workflows in a new clone.
---

# CI push reports

`<repo-a>` and `<repo-b>` are two separate GitHub repos, so they can't literally share one
folder. Each writes into its own `reports/` folder with a shared naming convention so reports
from both repos stay recognizable side by side.

> **Placeholders.** Replace `<repo-a>` / `<repo-b>` with your two repo names and `<tag-a>` /
> `<tag-b>` with the report tags each repo uses. Workflow filenames and the counter threshold
> below are examples — check your own workflows before relying on them.

**The two report workflows are the same in both repos:**

| Workflow | Trigger | Contains | Filename |
|---|---|---|---|
| `pr-report.yml` | Every PR (opened/synchronize/reopened) | Diff summary (PR base..head) + smoke result | `<tag>-pr-<ts>-<sha>.md` |
| `push-report.yml` | Every Nth push per branch | Diff summary only | `<tag>-push-<ts>-<sha>.md` |

**The nightly workflows differ per repo — this is the part to get right:**

| Repo | Workflow | Environment | Writes a report? |
|---|---|---|---|
| `<repo-a>` | `daily-e2e.yml` (cron) | primary test environment | No — HTML artifact only |
| `<repo-b>` | `daily-e2e.yml` (cron) | primary test environment ⚠ despite living in the secondary repo — inherited from `main` | No |
| `<repo-b>` | `<secondary>-daily-e2e.yml` (cron) | secondary test environment | Yes — `<tag-b>-smoke-<ts>-<sha>.md` |

So a `<tag-a>-smoke-*.md` file is written **only** by `pr-report.yml` — there is no separate
`smoke-report.yml` in `<repo-a>`; it was retired once the daily nightly made it redundant.
A `<tag-b>-smoke-*.md` file is written by both `pr-report.yml` and the secondary nightly.

`<tag>` is `<tag-a>` for `<repo-a>` and `<tag-b>` for `<repo-b>`:

```
<repo-a>/reports/<tag-a>-pr-<YYYYMMDD>-<HHMMSS>-<shortsha>.md
<repo-a>/reports/<tag-a>-push-<YYYYMMDD>-<HHMMSS>-<shortsha>.md
<repo-a>/reports/<tag-a>-smoke-<YYYYMMDD>-<HHMMSS>-<shortsha>.md

<repo-b>/reports/<tag-b>-pr-<YYYYMMDD>-<HHMMSS>-<shortsha>.md
<repo-b>/reports/<tag-b>-push-<YYYYMMDD>-<HHMMSS>-<shortsha>.md
<repo-b>/reports/<tag-b>-smoke-<YYYYMMDD>-<HHMMSS>-<shortsha>.md
```

- `<YYYYMMDD>-<HHMMSS>` — UTC timestamp of report generation, so filenames sort
  chronologically without opening them.
- `<shortsha>` — the short commit SHA the report is for.
- A PR gets **both** a `pr` report and a `smoke` report from one test run, not two —
  `pr-report.yml` runs the smoke lane once and writes both files from that single execution.

## Report contents

- **pr**: commit/diff summary (branch, pusher, commit log, `git diff --stat` for the PR's
  base..head range) **plus** a smoke-test result table.
- **push**: the same diff summary section, alone.
- **smoke**: the same smoke-test result table, alone.

## Finding the latest report of a given type

```bash
ls -t <repo-a>/reports/<tag-a>-pr-*.md    | head -1
ls -t <repo-a>/reports/<tag-a>-push-*.md  | head -1
ls -t <repo-a>/reports/<tag-a>-smoke-*.md | head -1

ls -t <repo-b>/reports/<tag-b>-pr-*.md    | head -1
ls -t <repo-b>/reports/<tag-b>-push-*.md  | head -1
ls -t <repo-b>/reports/<tag-b>-smoke-*.md | head -1
```

Read the file directly — it's short markdown, no tooling required.

## How "every Nth push" works

GitHub Actions has no native "run every Nth push" trigger. `push-report.yml` tracks it with a
small committed counter file per branch, `reports/.push-counters/<branch>.json`, bumped by
`scripts/bump-push-counter.js` on every push. Only when the count hits the threshold does it
signal the workflow to generate a report, then it resets to 0. The earlier pushes to a branch
produce no report — just a counter-update commit. That's expected.

## Regenerating a report locally (without waiting for CI)

Each repo has `scripts/generate-report.js <pr|push|smoke>`. It reads git history for the diff
sections and a JSON smoke result (e.g. `test-results/push-smoke.json`) for the smoke section —
both optional; missing either just narrows what the report can say.

```bash
cd <repo-a>   # or <repo-b>
npx playwright test --reporter=json --project=<the project the workflow runs> <spec files>
node scripts/generate-report.js pr      # or: push / smoke
```

Check each repo's `.github/workflows/pr-report.yml` (or the secondary nightly in `<repo-b>`)
for the exact project/spec list the CI smoke lane uses — one repo may cover all portals'
logins + dashboards while the other runs a smaller read-only lane:

```bash
npx playwright test --reporter=json --project=<portal> --project=<portal> \
  tests/<portal>/modules/<feature>.spec.js \
  tests/<portal>/modules/<feature>.spec.js \
  tests/<portal>/modules/<feature>.spec.js
```

If a portal is excluded from the smaller lane, confirm why before adding it — it may be a
known backend/login defect on that environment rather than an intentional omission. Check
that repo's known-defects docs, and add the portal's specs to the smoke command once fixed.

To exercise the push counter without N real pushes:

```bash
node scripts/bump-push-counter.js my-branch-name   # run up to the threshold
cat reports/.push-counters/my-branch-name.json
```

## How the workflows avoid retriggering themselves

Every report-writing workflow commits back to a branch:

- `push-report.yml` commits to the branch it ran on. Two guards stop that from looping:
  `paths-ignore: ['reports/**']` on the `push` trigger, and
  `if: github.actor != 'github-actions[bot]'` on the job. **Both must stay** — don't remove
  `paths-ignore` to "simplify" the trigger.
- `pr-report.yml` pushes to the PR's own head branch — this only works for PRs from a branch
  in the same repo, not a fork (the default `GITHUB_TOKEN` can't push to a fork). That step is
  `continue-on-error: true`; the reports still get generated and uploaded as an artifact
  either way.
- The secondary nightly is cron/dispatch-only, so it has no retrigger risk to guard against.
  The primary `daily-e2e.yml` in either repo commits nothing at all.

## Setting up a new clone / new repo secrets

All three workflows need the same portal login secrets each repo's main test workflow already
needs (see that repo's contributing docs, or its reports/secrets docs where present, for the
exact list — they differ slightly because the repos target different environments). Without
them the smoke step still runs and fails gracefully (`continue-on-error: true`) — the report
will just say the smoke run failed rather than blocking report generation. A smoke failure in
under ~15 seconds (instead of the usual few minutes) is the signature of missing/empty
secrets, not a real portal failure.

## When asked to change what a report contains

Edit `scripts/generate-report.js` in the relevant repo, not the workflow YAML files — the YAML
only decides *which* smoke specs run, on what trigger, and passes JSON output through
`PLAYWRIGHT_JSON_OUTPUT_NAME`; the script owns the markdown shape for all three types via its
`pr|push|smoke` argument. Keep both repos' scripts structurally parallel (same argument
handling, same section order, same table shape) even when their spec lists differ, since
side-by-side readability is the point of the shared naming convention.

## When asked to change a trigger or cadence

Change the `on:` block in the relevant workflow file, and the threshold constant in
`scripts/bump-push-counter.js` if the push cadence itself changes — it isn't read from the
workflow YAML. Update the corresponding contributing docs / reports doc in the same repo so
the docs don't drift from the actual trigger.
