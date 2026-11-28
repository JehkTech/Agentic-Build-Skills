# Lifecycle Playbook

Per-phase detail for the `queue` orchestrator. Each phase lists its **entry criteria**, the **producer**
work, the **review gate**, the **definition of done**, and the **artifacts** it must leave behind. Pull the
specific agent names from `agent-roster.md`.

The golden rule holds everywhere: nothing leaves a phase until an *independent* reviewer passes it, and every
verdict is recorded in `.orchestrator/state.json` + `PIPELINE.md`.

**Every cell in every phase is dispatched as an Instruction → Context → Constraints brief** (see SKILL.md,
"Delegation mechanics"). The phase entries below are written in that shape so you can lift them straight into a
brief: the **Produce** line is the *Instruction*, the **Entry** criteria + acceptance criteria + artifacts
from prior phases are the *Context*, and the **Gate** + **Done when** lines are the *Constraints* (the
definition of done and the required return format). Don't restate I→C→C per cell — just map these fields onto
it when you spawn the agent.

---

## Phase 0 — Intake & Discovery

**When:** always run the intake; run *discovery* only when the target folder already contains code.

**Produce:**
- Write the mission and success definition in plain language.
- Classify the **system type** (web app / mobile app / API or backend service / CLI / AI-ML service / mixed).
  This drives the whole roster.
- *Existing repo only:* spawn a **Codebase Onboarding Engineer** to produce a current-state map — structure,
  languages/frameworks, build & run commands, existing tests, CI, conventions, and obvious risk areas. Later
  every producer must conform to these conventions rather than inventing new ones.

**Gate:** none (this is framing), but the map itself should be sanity-checked for gaps before planning.

**Done when:** mission, system type, mode, and (if applicable) the current-state map are written to state.

**Artifacts:** `.orchestrator/state.json` seeded; `PIPELINE.md` created; discovery notes for existing repos.

---

## Phase 1 — Plan

**Entry:** intake complete.

**Produce (two cells):**
1. **Product Manager** turns the mission into a PRD: user problem, scope for the MVP, explicit out-of-scope,
   and a **numbered backlog of build items** each with acceptance criteria. Acceptance criteria are the
   contract the reviewer will later test against — keep them concrete and verifiable.
2. **Software Architect** (with **Backend Architect** for anything server-side) turns the PRD into a tech
   design: stack choice justified against the system type, component boundaries, data model, key ADRs
   (architecture decision records), and the risky-bit list.

**Gate:** **Security Architect** reviews the design for trust boundaries, authn/authz model, secret handling,
and data-exposure risk *before any code is written* — the cheapest place to fix a security flaw is here.

**Done when:** PRD + backlog + tech design exist and the security review is PASS.

**Artifacts:** `docs/PRD.md`, `docs/architecture.md` (+ ADRs), backlog written into `state.json`.

---

## Phase 2 — Scaffold

**Entry:** plan approved.

**Produce:** **Rapid Prototyper** stands up the skeleton — repo layout, dependency manifest, formatter/linter
config, a running "hello world" of the chosen stack, and a **CI stub** that at minimum installs, builds, and
runs an empty test suite. The goal is a green baseline everything else builds on.

**Gate:** **Code Reviewer** confirms the skeleton builds cleanly, conventions are sane, and the CI stub
actually runs.

**Done when:** `build` and `test` commands succeed on a clean checkout.

**Artifacts:** working skeleton, CI config, updated `PIPELINE.md`.

---

## Phase 3 — Build (the main loop)

**Entry:** scaffold green.

This is where the user's inner framework runs, **once per backlog item**:
`plan → develop → test → review → debug → test → document & report`.

**Produce:** route each item to its builder by system type (Backend Architect, Frontend Developer, Mobile App
Builder, AI Engineer — see roster). Independent items fan out in parallel; dependent items serialize.

For each item:
- restate goal + acceptance criteria;
- implement;
- write and run tests proving the acceptance criteria (evidence, not assertion);
- submit to review.

**Gate (per item):** **Code Reviewer** for correctness/maintainability **and** **Senior SecOps Engineer** for
secrets, injection, authz, and unsafe defaults. Either returning CHANGES_REQUESTED sends the item back to the
builder with findings; then it is re-tested before re-review. Max 3 retries, then BLOCKED → human.

**Done when:** every backlog item is PASS on review with green, evidenced tests.

**Artifacts:** feature code + per-item tests; each item's status flipped to `done` in state; a one-line
"what/why/verified" note per item in `PIPELINE.md`.

---

## Phase 4 — Integrate & System Test

**Entry:** all items built and unit-green.

**Produce:** **Test Automation Engineer** (and **API Tester** for services) builds the end-to-end / integration
suite that exercises real user journeys across the assembled system, plus test data setup/teardown.

**Gate:** **Reality Checker** — evidence required. Screenshots, logs, or recorded runs; "it should work" is a
fail. If the environment mirrors the user's real stack (e.g. an existing multi-portal app), reuse
existing E2E skills/selectors rather than rediscovering them.

**Done when:** the E2E suite is green with attached evidence and covers the PRD's core journeys.

**Artifacts:** integration/E2E suite, test evidence, coverage note.

---

## Phase 5 — Harden

**Entry:** system green end-to-end.

**Produce (parallel cells):**
- **Security Engineer** — dependency and code audit, authn/authz verification, secrets scan, input validation.
- **Performance Benchmarker** — measure against a stated budget (latency, throughput, bundle size, cold start
  as fits the system type) and fix the worst offenders.

**Gate:** **Reality Checker** confirms no unresolved high-severity security findings and perf is within budget.

**Done when:** high-sev list is empty (or explicitly accepted by the human) and perf meets budget.

**Artifacts:** security report, benchmark report, remediation commits.

---

## Phase 6 — Document & Report

**Entry:** hardened.

**Produce:** **Technical Writer** creates what a real team needs to operate this: `README` (setup + run),
API/interface docs, an **operator runbook** (deploy, rollback, common failures), and **release notes** for
this version. Documentation is derived from the code and tests as they actually are — not aspirational.

**Gate:** **Code Reviewer** does an editor pass: docs match reality, commands actually work, nothing stale.

**Done when:** a new engineer could set up, run, and operate the system from the docs alone.

**Artifacts:** `README.md`, API docs, `docs/runbook.md`, `CHANGELOG`/release notes.

---

## Phase 7 — Ship gate (HUMAN)

**Entry:** documented and green.

**Produce:** **DevOps Automator** prepares the release — build artifacts, deploy pipeline/manifest, env config
template (no real secrets committed), and a dry-run of the deploy against staging/preview if available.

**Gate: the human.** Present a ship brief: what shipped, test + security evidence, the runbook, the staging
result, and the *exact* production action you would take. Set `awaiting_human` in state and **stop**. Deploy to
production only after an explicit yes. Never deploy, spend, or publish on your own initiative.

**Done when:** the human approves and the approved action is executed and verified.

**Artifacts:** release artifacts, deploy pipeline, ship brief, post-deploy verification.

---

## Phase 8 — Maintain (loop back)

**Entry:** shipped, or an existing repo handed in for upkeep.

**Produce:** **Feedback Synthesizer** turns issues/feedback/monitoring into a prioritized backlog;
**Infrastructure Maintainer** handles ops/health. New items become Phase 3 backlog entries and re-enter the
inner loop.

**Gate:** **Code Reviewer** on every change, same as Phase 3.

**Done when:** the loop is quiescent — no open high-priority items — or the human ends the run.

**Artifacts:** refreshed backlog, maintenance changelog.
