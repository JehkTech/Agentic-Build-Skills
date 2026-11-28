---
name: portal-browser-test
description: >-
  [testing-and-quality] Drive a live browser session against a multi-portal web app (admin/customer/provider style)
  to log in, explore a flow, or verify a fix — grounded in the selectors, flows, and known
  defects your team already captured instead of rediscovering them by hand. Use for ad-hoc,
  human-in-the-loop browser checks that may later become Playwright specs.
---

# Portal browser test

Drives one of an app's portals directly via `@browser`, grounded in the verified flows and
defects already captured in `<e2e-suite>/` (source of truth: your suite's working instructions,
`CLAUDE.md`, cross-portal flow notes, test-data notes, and per-portal baseline docs).

This skill is for **ad-hoc, human-in-the-loop browser sessions** — reproducing a bug, checking
a fix landed, or exploring a flow that doesn't have a spec yet. It is not a replacement for a
Playwright suite: if a flow will be checked repeatedly, the output of this session should
become a spec under `<e2e-suite>/tests/`, not a standing manual habit.

> **Placeholders.** Replace `<e2e-suite>` with your E2E suite directory and
> `<credentials-file>` with your local, git-ignored credentials file. The selectors and routes
> below are shape examples — take the real ones from your own app and your suite's docs.

## Before starting

1. Read your `CLAUDE.md` / contributing guide for credential handling and the cross-portal
   constraints (selector discipline, async waits, security rules).
2. Identify the target portal and read the matching baseline/flow doc if one exists
   (e.g. `<e2e-suite>/docs/<portal>-baseline-flows.md`).
3. Resolve credentials from `<credentials-file>` (see your docs). If it doesn't exist yet,
   stop and ask the user to create it from `<credentials-file>.example` — never accept
   credentials pasted in chat.
4. Confirm no Playwright run is in flight in `<e2e-suite>` — its global setup may rewrite
   the same session state you're about to touch.

## Login, per portal

Point `@browser` at the portal's base URL from your suite's config, then follow the app's
documented login flow. Typical shapes:

- **Admin** — `<user-id>` + `<password>` → `Sign In` → wait for the second-factor screen
  (it can render several seconds after submit — don't conclude failure early) →
  `Send OTP` → `<otp-field>` → `Verify OTP` → confirm the dashboard.
- **Customer** — the mobile tab is often the default: `<mobile-field>` with national digits
  only → `Send OTP` → confirm the redirect to the OTP route → `<otp-field>` → `Verify OTP`
  → confirm the dashboard. Use only the configured test account, not other numbers seen in
  test data.
- **Provider** — select the `Provider` card on the user-type gate → `<username>` +
  `<password>` on the provider login page → `Login`. Some portals don't use OTP here. If
  login lands on `/` rather than a dashboard, confirm success via the shell nav (e.g. a
  button whose accessible name contains "home"), not the URL.

## While exploring

- Ground every selector in what the live accessibility tree / DOM actually shows. If a probe
  script already exists for what you need (`<e2e-suite>/dev-tools/probe-*.js`), read its
  output or re-run it rather than guessing.
- Treat "element not visible yet" as "wait longer," not "doesn't exist" — post-submit steps
  usually render asynchronously.
- Nav buttons may carry icon alt text in their accessible name (e.g. `"home Home"`,
  `"wallet Wallet"`) — match by substring.
- Don't assert or conclude based on counts, balances, or transaction totals — they drift
  between sessions.
- Cross-portal flows (e.g. record creation → provider transit update → admin clearance)
  span several separate logins; capture the record ID and any reference numbers as you go so
  the next portal's session can look them up. Check your suite's flow notes for the expected
  sequence.

## Known defects to recognize, not "fix"

- Provider-style nav may be a no-op from sub-routes — only the root honours nav clicks.
- A wallet-transactions endpoint may 400 for wallet-less accounts and retry in a loop.
- Component-library select fragility (no test ids yet) and creation-validation bugs are
  common — check your suite's known-defects list before working around them.

If a screen behaves like one of these, don't spend time working around it beyond what's
needed to continue the flow — note it and move on.

## Wrapping up

- Summarize what you did and found in plain terms: what flow, what portal, what you verified
  or reproduced, and anything that didn't match the documented behavior.
- If you hit a genuinely new defect, describe it precisely enough that it could become a
  Playwright assertion later — the selector, the expected vs. actual behavior, and repro
  steps.
- If this exploration should become a permanent regression check, say so explicitly and
  point at `<e2e-suite>/tests/<portal>/specs/` as where it would live — writing the actual
  spec is a separate, deliberate step, not an automatic follow-on.
- Never include credential values, OTPs, or raw session tokens in the summary, even if you
  saw them in the DOM or a network response.
