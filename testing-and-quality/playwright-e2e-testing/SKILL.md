---
name: playwright-e2e-testing
description: >-
  [testing-and-quality] Guidance for executing, debugging, and extending a Playwright E2E suite that drives several
  portals/apps across multiple environments (e.g. stage/demo). Defines agentic procedures,
  failure analysis, and env configuration. Use when asked to run, debug, or extend browser E2E
  tests in such a suite.
---

# Playwright E2E testing

This skill guides any AI agent to run, debug, and extend a Playwright End-to-End suite that
covers multiple portals and environments.

> **Placeholders.** Adapt these to your suite: `<env>` = environment name (e.g. `stage` or
> `demo`); `<portal>` / `<module>` = the portal and module under test; `<url>` = the page being
> inspected; the `npm run test:*` names below are examples — use your suite's scripts.

## Agentic test execution procedures

When tasked with executing or modifying tests in this workspace, follow these procedural steps:

### 1. Pre-flight environment validation

Before launching any test run, verify the local environment setup:

* Ensure `.env.<env>` exists in the test repository root (and any env file for a second
  environment you actually use).
* Check that all necessary base URLs and login credentials are loaded.
* **Pre-flight check:** always run your suite's fast smoke lane first (e.g.
  `npm run test:smoke`). It is a low-cost diagnostic for credentials, gateways, and routing.
  If smoke fails, do not execute heavier suites.

### 2. Diagnostic & failure analysis workflow

If a test case fails, follow this triage flow to isolate the root cause instead of repeatedly
running full suites:

1. **Identify the failure type:**
   * **Auth failure:** the run failed early with `element not found` or redirected to a login
     route. Re-mint and cache the session files with your login/setup script (e.g.
     `npm run test:login`).
   * **Selector drift:** the element was not found but the session is active. Run a single
     module check (e.g. `npm run test:module -- <portal> <module>`) with `--headed` to watch
     the live viewport.
   * **Structural change:** the page structure or path changed. Use `npx playwright codegen
     <url>` or inspect your local portal/page registry (e.g. `config/modules/`).
2. **Run targeted tests only:**
   * Isolate a single module with your module script (e.g.
     `npm run test:module -- <portal> <module>`).
   * Use `--grep` / `--grep-invert` tags (e.g. `@crud`, `@destructive`) to target specific
     tests.

### 3. Writing and maintaining specs

* **Strict separation of concerns:** portal specs must remain thin declarative shells. Keep
  selector references, routing paths, and page actions in `config/` and `framework/`.
* **Zero residual state on shared environments:** use randomized/seeded data so repeated runs
  do not collide. Every create or modify operation needs a matching teardown that removes
  precisely the record it created.
* **Do not add complex dependencies:** keep unrelated modules independent so a failure in one
  module does not cause a waterfall of skips in other pages.
