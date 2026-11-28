# Worked money-flow example — manual debit reconciliation

A template for any debit/deduction/refund spec. A representative flow (admin, new UI, Reports →
Manual Debits): upload a manual-fuel spreadsheet → each line matches a customer wallet → collect
approvals from **different** admins → debit. Automation drives **upload → match → preview** and
stops; approvals + apply are the human maker-checker step.

## The matcher (how a line finds a customer)

A typical match order: **CARD** (card no) → **PLATE** (compacted vehicle reg = stored
`truck_number`) → **NAME** (`UPPER(TRIM(company_name))`). First basis with any account decides.
Exactly one account → `MATCHED`; several → `AMBIGUOUS` (a person must Pick account); none →
`UNMATCHED`; matched but no wallet in the line's currency → `NO_WALLET`.

To match a **disposable test customer** cleanly, leave Card No and Vehicle Reg No blank so it
falls to NAME, and set Company Name to that customer's exact `company_name` in a currency it
actually holds. A shared name (e.g. several "Test Company") is AMBIGUOUS by design — either pick
the account in the UI, or use a unique company name / plate for a clean `MATCHED`.

## The upload sheet

One sheet, header row + data rows; only rows with **Transaction Mode = MANUAL** are imported.
Columns the importer keys on: Transaction No, Transaction Mode, Card No, Vehicle Reg No,
Currency, Transaction Date, Transaction Time, Amount, Company Name.

**Date gotcha:** the importer concatenates `Transaction Date` + " " + `Transaction Time`. If the
date cell carries a time component it becomes e.g. `"2026-11-14 0:00:00 10:00:00"` and the upload
is **refused** ("not a date and time"). Write `Transaction Date` as a **date with a date-only
number format** (`d-mmm-yy`), and `Transaction Time` as text (`"10:00:00"`).

Keep a tiny committed fixture under `tests/fixtures/` (e.g. `manual-debit-sample.xlsx`: one test
company, a 1.00 amount, one MANUAL row). If no xlsx lib is in the suite's deps, use a committed
fixture rather than generating at runtime; its Transaction No is fixed, so on a dirty environment
the backend may dedupe it — refresh it if a re-run shows 0 lines.

## Spec shape (gated, preview-only)

```ts
const RUN_FINANCE = /^(1|on|true|yes)$/i.test(process.env.RUN_FINANCE ?? "");
test.describe("Admin Manual Debits @triage @<KEY>", () => {
  test.skip(!RUN_FINANCE, "gated: set RUN_FINANCE=1 (never approves/applies)");
  test("upload → match → maker-checker preview — no approve/apply @crud", async ({ page }) => {
    // ensureLoggedIn + enable new UI + goto /reports, select "Manual Debits"
    // Upload spreadsheet → modal → Choose spreadsheet (setInputFiles the fixture) → Upload
    // expect the batch row (file name, "1 line"); a bad sheet would keep the modal with
    //   "Upload refused; nothing was saved"
    // open the batch → expect the maker-checker rule text ("approvals from different admins")
    //   and either a "Pick account" control or a Matched account
    // HARD STOP — never click Approve / Apply
  });
});
```

Behaviour rule (in the suite's behaviour-rules file): `actions:["create"]`,
`writeGate:{ RUN_FINANCE:"1" }`, `entity:"manual debit batch (preview only — no approve/apply)"`,
a `cleanup` noting it leaves one un-applied batch, and a `note` citing the ticket key.
