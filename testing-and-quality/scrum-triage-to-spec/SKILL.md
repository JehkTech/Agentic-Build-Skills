---
name: scrum-triage-to-spec
description: >-
  [testing-and-quality] Turn a VERIFIED ticket into a durable Playwright regression test in your E2E suite, so every
  triage leaves coverage behind instead of evaporating. Use this right after you have confirmed
  a ticket works (or is fixed) on the test environment — whenever the user says "add a spec for
  this", "capture this as a test", "turn this triage into a test case", "each triage should add
  to our tests", or finishes verifying a ticket and wants it recorded in the suite. It scaffolds
  the tagged spec in the correct lane (read module vs. gated mutation), wires money flows to stop
  at preview, appends the triage register, regenerates any generated coverage/flow docs, and
  verifies the drift checks pass before committing. Also use it to set the @triage/@<KEY> naming
  convention on a spec.
---

# Ticket triage → Playwright spec

Each verified triage should leave a durable test in your E2E suite, under a naming convention
that makes the whole set discoverable (`--grep @triage` or a per-ticket tag). This skill encodes
that workflow end to end so the specs integrate cleanly and the suite's generated docs stay in
sync — the part that breaks CI if you forget it.

> **Placeholders.** This skill is written with placeholders you adapt to your project:
> `<e2e-suite>` = your Playwright E2E suite directory; `<KEY>` = a ticket id; `@<KEY>` = your
> per-ticket tag (use your tracker's project key, e.g. `@proj-1234`); `.env.<env>` = your test
> environment's env file. Replace them with your own names on first use.

**Prerequisite:** the ticket is already *verified* (you drove it on the test environment or read
the merged PRs). This skill captures a known-good behaviour as a regression; it is not for
discovering whether the feature works. If you haven't verified it yet, do that first (with your
own portal-testing / E2E skills), then come back.

## The naming convention (non-negotiable, it's how the set stays findable)

- Tag every triage-derived spec **`@triage`** and **`@<KEY>`** (e.g. `@proj-1234`), in the
  `test()`/`describe()` title so Playwright `--grep` selects it.
- Top-of-file header comment: `// <KEY>: <short title> — verified <YYYY-MM-DD>`.
- Append one row to your triage register (`docs/TRIAGE_TEST_MAP.md`):
  `| KEY | title | spec file | verdict | date |`.

## Step 0 — orient (read before you write)

Read these; they hold the traps that waste the most time:
- Your suite's `CLAUDE.md` / contributing guide — the suite's lanes, the module-registry
  contract, the "never invent a selector" rule, and the **generated-docs** rules (the
  coverage/flow doc generators and any behaviour-rules file). This is the single source of truth.
- The workspace testing policy (one level up) — the finance/money-movement testing policy.
- `docs/TRIAGE_TEST_MAP.md` — the register you'll append to.

Work on the branch the suite tests live on. If the shared checkout is on someone else's branch
with uncommitted files, don't switch — use a worktree (see `references/worktree.md`).

## Step 0.5 — write the Test Spec first (it drives everything below)

Before classifying or writing any Playwright code, fill a **Test Spec** for the ticket —
copy your `docs/TEST_SPEC_TEMPLATE.md` to `docs/test-specs/<KEY>.md` and complete it:

- **Identity** (what / why / who / how / where) + **VERDICT**.
- **WHO** table — pick roles from your role taxonomy (`docs/TEST_SPEC_ROLES.md`), never from
  memory; reconcile "expected behaviour" against the RBAC matrices for privileged roles.
- Keep the **UI** and/or **API** section that applies (categorize first — UI vs backend).
- The **scenario matrix** — generate from the WHY, cap by risk (Bug ≤4 · RBAC ≤6 · Money ≤5 ·
  Feature ≤8), and list what you dropped.

The spec's scenario rows *are* the cases you then automate below. Commit the Test Spec with the
Playwright spec in the same change.

## Step 1 — classify the ticket → pick the lane

Decide what kind of surface the ticket added, because that decides where the spec goes:

| Surface | Lane / location | Pattern |
|---|---|---|
| A read-only screen, tab, list, filter, column | `tests/<portal>/modules/<feature>.spec.ts` (or `new-ui/`) | `defineModuleSuite` — extend an existing module spec if one exists, else add a module + registry entry |
| A write flow (create/edit) | `tests/mutations/<portal>/<feature>.spec.ts` (gated) | procedural `test()`, mirrors an existing mutation spec |
| A **money flow** (debit, deduction, cash-loading, refund) | `tests/mutations/<portal>/<feature>.spec.ts`, **gated behind a `RUN_*` env** | procedural, **preview/validation only** — see below |
| Cross-portal (record created in one portal lands in another) | `tests/workflows/` | builds its own contexts |
| Backend-only / no UI (consumer, audit event, validator) | no browser spec | capture as an API/security spec or just record the verdict in the register with "no UI/E2E surface" |

**Prefer extending an existing spec** over adding a new file — e.g. a new tab on an existing
page is one line added to that module spec's `tabs` array (+ a `// <KEY>` note). Smaller diff,
no new registry/behaviour wiring.

## Step 2 — write the spec (never invent a selector)

Every selector must be one you captured live during the triage, or that already exists in the
suite. If you need one you don't have, probe the live DOM first (your `dev-tools/` probes).
Assert on **structure and labels, never data values** (counts/balances drift).

- **Module (read) spec:** spread the `config/modules/<portal>` registry entry, add a `read`
  block (`tabs` / `table` / `ui.{search,columns,buttons,filters}` / `ui.newUi` for a new UI).
  Add the `@<KEY>` note in the file header.
- **Mutation (write) spec:** procedural. Start authenticated via project `storageState`;
  import your shared helpers (`ensureLoggedIn`, `NAV_TIMEOUT`, `EXPECT_TIMEOUT`); enable the new
  UI helper when the feature lives there. Tag the test `@triage @<KEY>` (+ `@crud`).

### Money flows stop at preview — this is a hard rule, and a better test anyway

A debit/deduction/refund spec drives **upload → match → preview only**. It never approves and
never applies, because:
1. applying moves real (test) money, and the money-movement rule says the real approvals/
   page belong to the human; and
2. the control is **maker-checker** — approvals must come from *distinct* admins, so a single
   automated actor approving as several admins would defeat the very control under test.

So: gate the whole spec behind a `RUN_FINANCE=1`-style env (`test.skip(!RUN, ...)`) so it's off
the nightly and on-demand lanes; target **only a disposable test customer** (never a
real-named/production-mirrored account) with a **tiny amount (~1.00)**; and hard-stop before
Approve/Apply. See `references/manual-debit.md` for a worked money-flow example (fixture shape,
the date-format gotcha, the ambiguity/pick-account path).

## Step 3 — wire it into the suite's generated docs (the step that breaks CI if skipped)

If the suite has drift-checked generated docs, a new/renamed spec that isn't reflected makes the
coverage check (and sometimes the flow check) fail. So, in the same change:

1. **Procedural specs need a behaviour rule** in the suite's behaviour-rules file — add an
   entry: `{ suite:"<suite>", spec:"<path>", flow:"<name>", needs:[...], cleanup:"...",
   rules:[{ actions:["create"|...], writeGate:{ RUN_FINANCE:"1" }, entity:"...",
   portals:["admin"], note:"<KEY>. ..." }] }`. (Module-suite specs classify themselves —
   no rule needed.)
2. Regenerate the coverage docs (and, for a module spec, the flow docs).
3. Verify the coverage/flow drift checks **both exit 0** before you commit. Commit the
   regenerated `docs/coverage/*` and `docs/flows/*` with the spec.

Use `scripts/wire-and-verify.sh <suite-dir>` to run the regenerate+check sequence and print a
clear PASS/FAIL. If a check fails, read its output — usually a missing/renamed behaviour rule.
(Adjust the npm script names in that helper to match your suite.)

## Step 4 — parse-check, register, commit

- Confirm the spec parses and is collected: `node_modules/.bin/playwright test --list -g
  "@<KEY>"` (use the **local** binary, not `npx` — npx may grab a different Playwright).
  A gated spec still lists (it's skipped, not absent). In a worktree, symlink `node_modules`
  and your env file first — see `references/worktree.md`.
- Append the row to `docs/TRIAGE_TEST_MAP.md`.
- Commit by **explicit path** (shared checkout — never `git add -A`): the spec, any fixture,
  the behaviour rule, the regenerated `docs/coverage/*` + `docs/flows/*`, and the register.
  End the message with the repo's co-author attribution line. `git pull --rebase` before push.

## Step 5 — report honestly

State: the spec path + tags, the lane/gate, whether it was **run against the test environment**
or only authored+parse-checked (e.g. a money spec that's gated and awaiting a live run), and the
row added to the register. If a money flow was staged, say which test customer/wallet/amount was
previewed and that approvals/apply remain the human step.

## References
- `references/worktree.md` — committing to the suite branch without disturbing a shared
  checkout (worktree + the `node_modules`/env-file symlink gotchas).
- `references/manual-debit.md` — a worked money-flow (manual debit reconciliation) example.
- `scripts/wire-and-verify.sh` — regenerate + drift-check the generated docs.
