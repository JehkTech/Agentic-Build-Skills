# Agentic Build Skills

A library of self-contained agent skills, organised by **what you want to do** rather than by
vendor. Each skill is one folder with a `SKILL.md` and whatever references, scripts or assets
it needs. Skills are environment-agnostic: replace placeholders such as `<env>`,
`<e2e-suite>` and `<credentials-file>` with values from your own project.

## Find a skill by job

| Category | Skills | Use it when you want to… |
|---|---|---|
| [agent-workflow](#agent-workflow) | 12 | automate the agent itself — hooks, rules, subagents, loops, reviews, PRs |
| [testing-and-quality](#testing-and-quality) | 5 | run or debug E2E tests, drive a browser, or regenerate CI test reports |
| [data-analytics](#data-analytics) | 12 | query, analyse, visualise or model data in BigQuery and notebooks |
| [data-engineering](#data-engineering) | 8 | build, orchestrate and troubleshoot data pipelines on GCP |
| [cloud-and-governance](#cloud-and-governance) | 4 | verify cloud auth, attribute resources, assess security, prevent data loss |
| [databases](#databases) | 2 | work with Supabase or apply Postgres performance best practices |
| [design-and-creative](#design-and-creative) | 3 | prompt for imagery, teardown a design, or build a scroll-film site |
| [marketing](#marketing) | 2 | plan growth experiments or improve organic search |
| [reporting-and-tooling](#reporting-and-tooling) | 2 | produce a sprint report or manage Python dependencies |

## agent-workflow

Skills that shape how the agent works, rather than what it builds.

- **automate** — create Cursor Automations for recurring agent tasks.
- **create-hook** — write `hooks.json` and hook scripts to react to agent events.
- **create-rule** — add persistent guidance (`AGENTS.md`, Cursor rules, file-specific patterns).
- **create-subagent** — define custom subagents with their own prompts and tools.
- **find-skills** — discover and install a skill when you don't know what exists.
- **loop** — re-run a prompt or skill on a fixed or variable interval.
- **queue** — run an entire software lifecycle with specialist subagents and review gates.
- **review** — review code changes with the Bugbot or Security Review subagent.
- **review-bugbot** — bug-focused code review only.
- **review-security** — security-focused code review only.
- **skill-repair** — repair and reinstall a skill whose install failed (`manifest.json`).
- **split-to-prs** — split changes, a branch or a chat into small reviewable PRs.

## testing-and-quality

Browser, API and CI-report testing. Read-only checks are the default; mutating flows are
gated and use disposable data.

- **playwright-e2e-testing** — execute, debug and extend a Playwright suite across portals/environments.
- **portal-browser-test** — ad-hoc, human-in-the-loop browser exploration grounded in known selectors and defects.
- **portal-push-report** — locate, explain or regenerate CI PR/push/smoke markdown reports.
- **scrum-triage-to-spec** — turn a verified ticket into a tagged Playwright regression spec and keep generated docs in sync.
- **swagger-partner-api-test** — exercise a partner API through Swagger UI, including token exchange and known gotchas.

## data-analytics

Querying, analysis, notebooks and ML — mostly BigQuery-centred.

- **bigquery-ai-ml** — build and evaluate ML/GenAI models with BigQuery ML.
- **bigquery-bigframes** — pandas/scikit-learn-style Python over BigQuery via BigFrames.
- **bigquery-data-transfer-service** — discover and inspect Data Transfer Service configurations.
- **bigquery-graph** — query and define property graphs in BigQuery.
- **bigquery-sql** — optimise BigQuery SQL for correctness, speed and cost.
- **building-data-apps** — build dashboards/apps with React + Vite or Streamlit, optionally with Gemini chat.
- **data-autocleaning** — data-quality checks and transformation for Dataform/dbt/BigQuery.
- **dataform-bigquery** — write and review Dataform pipelines.
- **dbt-bigquery** — create, modify and optimise dbt models on BigQuery.
- **discovering-gcp-data-assets** — find and inspect BigQuery, BigLake and Spanner assets and metadata.
- **ml-best-practices** — general ML/statistics workflow: clustering, classification, forecasting, evaluation.
- **notebook-guidance** — Jupyter notebooks for analysis, including BigQuery `%%bqsql` and validation rules.

## data-engineering

Pipelines, orchestration and compute on Google Cloud.

- **federate-lakehouse-catalog** — set up BigQuery Lakehouse federated Iceberg catalogs.
- **gcp-composer-troubleshooting** — diagnose Cloud Composer / Airflow problems.
- **gcp-data-pipelines** — primary entry point for designing and orchestrating GCP data pipelines.
- **gcp-dataflow** — build, package and debug Apache Beam / Dataflow pipelines and Flex Templates.
- **gcp-managed-airflow-migrations** — migrate Airflow DAGs to Managed Service for Apache Airflow.
- **gcp-pipeline-orchestration** — generate or update orchestration pipeline configurations.
- **gcp-pipeline-resource-provisioning** — provision pipeline resources declaratively via `deployment.yaml`.
- **gcp-spark** — Spark ETL on Dataproc (cluster and serverless) with Iceberg, BigQuery and Spanner I/O.

## cloud-and-governance

Guardrails and operational checks for shared cloud environments.

- **accidental-data-loss-prevention** — require explicit consent before irreversible deletes or destructive commands. Bundles `scripts/ai-kill-switch.sh`, a consented wipe for all local AI-chat traces (see below).
- **enforcing-resource-attribution** — make CLI commands carry the right project/resource attribution.
- **gcloud-auth-verification** — identify and fix missing Google Cloud authentication.
- **gcs-security-assessment** — assess GCS posture, SAIF alignment and risky buckets.

## databases

- **supabase** — any Supabase task: Database, Auth, Storage, Edge Functions, Realtime, SSR integrations.
- **supabase-postgres-best-practices** — Postgres query, schema and performance guidance from Supabase.

## design-and-creative

- **design-image-prompt-engineer** — write detailed prompts for professional AI-generated photography.
- **design-teardown** — measure two sites from live CSS and produce a token diff plus an interactive HTML teardown.
- **scroll-film-studio** — build a cinematic scroll-scrubbed website (code-only or generated-footage lane).

## marketing

- **marketing-growth-hacker** — growth experiments, funnels, viral loops and acquisition channels.
- **marketing-seo-specialist** — technical SEO, content optimisation and organic growth.

## reporting-and-tooling

- **jira-sprint-report** — daily sprint status report as markdown + Word, with optional email delivery.
- **managing-python-dependencies** — keep Python dependencies project-local instead of global `pip install`.

## Install a skill

Copy the **skill folder**, not the category folder, into your agent's skills directory. For
Claude Code:

```bash
mkdir -p ~/.claude/skills
cp -r testing-and-quality/playwright-e2e-testing ~/.claude/skills/
```

Restart the agent and check its skill list. The result must land at
`~/.claude/skills/<skill-name>/SKILL.md`; the category folders exist only to make this repo
browsable. Cursor-specific skills (`automate`, `create-hook`, `create-rule`,
`create-subagent`) target Cursor's own configuration — follow the instructions inside them.

## Local AI chat kill-switch

`cloud-and-governance/accidental-data-loss-prevention/scripts/ai-kill-switch.sh` is a standalone
companion to the data-loss-prevention skill. It permanently wipes every local AI-chat store on
this machine while keeping credentials, settings, skills, plugins, bookmarks and saved passwords,
so the tools stay usable.

```bash
mkdir -p ~/.local/bin
cp cloud-and-governance/accidental-data-loss-prevention/scripts/ai-kill-switch.sh ~/.local/bin/ai-kill-switch
chmod +x ~/.local/bin/ai-kill-switch
echo "alias wipeai='$HOME/.local/bin/ai-kill-switch'" >> ~/.bashrc
```

Run `wipeai --dry-run` first to list targets without changing anything. A real run must be
started from a standalone terminal, not from inside an AI agent or browser: it closes running
agents/browsers, asks you to type `PURGE`, shreds the chat stores, signs browsers out, clears
shell and clipboard history plus Trash, then prompts for `sudo` to run `fstrim` on `/`.

### Platform and discovery

This first version targets **Ubuntu 26.04 LTS (GNOME)** and `$HOME` paths only. It does **not**
discover installs dynamically — it checks a fixed list of known locations: `~/.claude` and
`~/.config/Claude` (Claude Code/Desktop), `~/.local/share/opencode` and
`~/.config/ai.opencode.desktop`, `~/.config/Code` and `~/.copilot` (Copilot/VS Code), the Chrome,
Brave and Chromium snap profiles, plus shell history, copyq clipboard history and Trash.
`wipeai --dry-run` prints the exact paths it checks on your machine.

Support for macOS, Windows and other Linux desktops is planned. Adding a platform means adding
its path list to the script; the chat-store categories and the wipe/confirmation flow stay the
same. Do not assume coverage on an unlisted OS until that platform profile exists.

Environment overrides: `SHRED_PASSES` (default `2`) and `KEEP_SHELL_HISTORY=1` to scrub only
AI-related shell-history lines instead of wiping the file.

Cloud copies and other PCs are not affected; clearing sync metadata locally avoids re-seeding
history. On an unencrypted ext4/NVMe disk, overwrite + TRIM is unrecoverable by normal recovery
tools but is not a forensic guarantee — full-disk encryption is needed for that.

## Adding or moving a skill

- Keep one folder per skill and make the `name` in `SKILL.md` match the folder name.
- Keep references, scripts and assets inside the skill folder so it works when copied alone.
- Put "Use when …" triggers in the frontmatter `description` so agents can find the skill,
  and prefix it with `[<category>]` to show which job it belongs to.
- Keep real credentials, hostnames, internal repo/doc names and account data out of the
  content — use placeholders instead.
- Update the category list above when you add, rename or move a skill.
- Some skills carry their own licence metadata in `SKILL.md`; respect it.
