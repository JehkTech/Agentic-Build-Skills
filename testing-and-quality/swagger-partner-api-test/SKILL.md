---
name: swagger-partner-api-test
description: >-
  [testing-and-quality] Test a partner integration API purely through its Swagger UI (`<swagger-url>`) — token
  exchange, the server-selection gotcha, and known param/response quirks discovered during
  live testing. Use when the user wants to test, verify, or explore partner API endpoints via
  Swagger without driving the portal UI or a raw HTTP client.
---

# Swagger-only partner API testing

Use this when the task is "test the partner API in Swagger" — no portal UI automation, no raw
curl/JS from a sandbox (the API host may only be reachable from a real browser). Every step
below happens inside the Swagger UI tab.

> **Placeholders.** Adapt these to your environment: `<swagger-url>` = the Swagger UI URL,
> `<api-host>` / `<demo-api-host>` / `<stage-api-host>` / `<prod-api-host>` = the servers in
> your environment, `<customer-portal-url>` = the portal where keys are minted, and
> `<credentials-file>` = your local, git-ignored credentials file. Endpoint paths and body
> shapes below are the pattern to look for; confirm them against your own Swagger docs.

Swagger UI: `<swagger-url>` (typically `https://<api-host>/<app-path>/api-docs/partner/#/`).

## 0. Prerequisite: get an access_key + secret (one-time, outside Swagger)

Swagger cannot mint credentials for you — the first token exchange needs an `access_key` /
`secret` pair that only exists after a human (or you, on their behalf) generates one in the
customer portal:

1. Log into `<customer-portal-url>` (email + password, or mobile + OTP).
2. Go to the profile page (e.g. the avatar icon, top right) → **API access keys**.
3. Click **Generate key**, fill in a description, click **Create**.
4. A "Save your credentials" dialog shows the `access_key` and a masked `secret`.
   **Use the copy buttons next to each field — do not retype or read the values from a
   screenshot.** Manual transcription is the most common cause of a 401 "Invalid access_key
   or secret" on the very next step. Paste the copied values straight into the Swagger request
   body.
5. Click **"I have copied the secret"** to close the dialog — after that, the secret can't be
   retrieved again (only regenerated).

If a working access_key/secret pair already exists (e.g. from a local API client environment
or a previous session), skip straight to step 1.

## 1. Select the right server — every single time

The Swagger page has a **Servers** dropdown near the top. A typical set of options is:

- `https://<demo-api-host>` — often the default that loads first
- `https://<stage-api-host>` — the test environment (matches the test portals)
- `https://<prod-api-host>`
- `http://localhost:5000`

**Known gotcha:** the dropdown can silently reset to the default host on every fresh page
load / deep-link navigation, even if you set it correctly earlier in the same session. If you
navigate directly to an endpoint's anchor URL, re-check and re-select
`https://<stage-api-host>` **before** clicking "Try it out" — otherwise the request silently
goes to the default host and you'll either get a false 401 (key doesn't exist there) or hit
test data that doesn't match what's in the portals.

Verify by reading the generated **curl** command or **Request URL** shown after Execute —
both display the actual host used, which is the only reliable confirmation the dropdown
selection actually applied.

## 2. Token exchange (Partner Authentication section)

Two calls, in order, both under **Partner Authentication**:

1. **POST `/customer/api/v2/partner/auth/token`** — no auth. Body:
   ```json
   {"access_key": "<your access_key>", "secret": "<your secret>"}
   ```
   Success response: `{"success":true,"data":{"accessToken":"<partner JWT>"}}`. This is
   **Step 1 of 2** — the partner token can only be used to call `/partner/internal/login`,
   nothing else.

2. **POST `/customer/api/v2/partner/internal/login`** — requires the partner token as a
   Bearer credential (see step 3 below). Body:
   ```json
   {"mobile": "<subscriber number, no country code, no leading zero>", "country_code": "<dialling code, no +>"}
   ```
   Success response: `{"success":true,"data":"<user JWT>"}` — note the **user token is the
   bare string value of `data`**, not `data.accessToken` (inconsistent with the auth/token
   response shape above — don't assume the same field path for both).

   **Country-code gotcha:** the portal profile page's displayed "Country" field is not
   reliable for picking `country_code`. If login fails with "No account found for this mobile
   number", try the dialling code that matches the number actually used to log into the
   customer portal (check `<credentials-file>` / the credentials doc), not the country name
   shown on the profile page — the two can be inconsistent for a given test account.

## 2a. The ID-format trap (critical — often the biggest time-sink)

Every path/query param named `driver_id`, `truck_id`, `trailer_id`, `consignment_id`, or the
wallet `transaction_id` expects the resource's **internal GUID** — not the human-readable code
you see everywhere in the portal UI (e.g. `<PREFIX>-AB12CD`). Passing the display code gives
a clean, misleading error: `400 "<field> must be a valid GUID"`. There may be **no page that
shows the raw GUID** — you must fetch it from an API response:

| Need a GUID for... | Call this endpoint | Read this field |
|---|---|---|
| `driver_id` | `GET /manage-consignment/drivers` (or `/manage-driver/get-onboarded-drivers`) | `data[].id` — the row's `unique_id` is the portal display code, a different string |
| `truck_id` | `GET /manage-consignment/trucks` (or `/manage-truck/get-onboarded-trucks`) | `data[].id` |
| `trailer_id` | `GET /manage-consignment/trailers` (or `/manage-trailer/get-onboarded-trailers`) | `data[].id` |
| `consignment_id` | `GET /manage-consignment/consignments` | `data[].id` — again distinct from `data[].unique_id` (the display code) |
| wallet `transaction_id` (for `/wallet/invoice`) | `GET /wallet/transactions` | `data.wallets[].id` — **not** `data.wallets[].transaction_id`, which is the display code |
| `country_id` (for the three `required-document(s)` endpoints) | `GET /wallet/transactions`, any row's `meta_data.provider_service.provider_country_id` — or a driver/truck/trailer detail response if it exposes one | a country GUID |

Fetch one of the list endpoints above first, grab a real `id`, and reuse it — don't try a
display code and assume the endpoint is broken.

## 3. Authorize once, reuse for every other call

Click the **Authorize** button (top of the page, padlock icon). Three schemes appear:

- **partnerAuth (Bearer)** — paste the partner token here. Only valid on
  `/partner/internal/login`.
- **bearerAuth (Bearer)** — paste the user token here. Valid on every other secured endpoint.
- **apiKeyAuth (apiKey)** — a separate static key for the file-upload helper endpoint only;
  usually already configured if a partner previously set it up.

Once both are set, every "Try it out → Execute" on a secured endpoint automatically includes
the right header — no need to touch the Authorize dialog again unless a token expires (both
tokens are short-lived; re-run step 2 if you start getting 401 "Invalid token").

## 4. Known documentation gaps — don't waste time treating these as your own mistake

These endpoints require parameters or bodies that the Swagger example values don't disclose.
If you hit one of these errors, apply the fix directly rather than assuming your setup is
wrong:

| Endpoint | Symptom | Fix |
|---|---|---|
| `GET /wallet/transactions` | 400 "is_refund_transaction is required" | Add `?is_refund_transaction=false` (or `true`) to the query string |
| `GET /docs/truck` | 400 "truck_id is required" | Add `?truck_id=<id>` even though Swagger lists no parameters |
| `GET /docs/trailer` | 400 "trailer_id is required" | Add `?trailer_id=<id>` even though Swagger lists no parameters |
| `GET /manage-driver/required-documents`, `/manage-truck/required-document`, `/manage-trailer/required-document` | 400 "country_id must be a valid GUID" | `country_id` must be a real country GUID — see §2a for where to pull one from |
| `POST /wallet/currency-conversion` | 400 "amount is not allowed" / "value is not allowed" | The correct body field name wasn't identified in prior testing — inspect the response `data` schema in Swagger's model viewer, or ask the backend team, before assuming the request is wrong |
| `POST /manage-consignment/check-required-balance` | 400 "quantity is required" / "creator_role is required", then 400 "currency_used is required" | Body needs at least `quantity`, `creator_role` (e.g. `"CUSTOMER"`) **and** `currency_used` (e.g. `"TZS"`) — confirm the complete set, adding fields one 400 at a time |
| `GET /wallet/service-fee` | 500 "Something went wrong!" with a portal-style `service_id` (a display code) | Untested whether a GUID `service_id` fixes this or it's a live bug — try the GUID from a service/provider response first, and treat a persisting 500 as a bug per §5 |

## 5. Known live bugs (reproduce, don't "fix" your request)

If these return errors, that's the API, not you:

- `GET /customer/api/v1/docs/driver/all` → 500 "Something went wrong!"
- `GET /customer/api/v2/all-user-config/webhook-events-doc` → 500 "Something went wrong!"
- `GET /api/v1/provider/get-service-types-partner` → 404 Not Found on stage

## 6. Scope discipline

Read-only GETs (and read-style POSTs like `check-existing-driver-truck-orders`, `get-place`)
are safe to run freely against the test environment. Before running any of the following
against shared test data, confirm with the user first — they mutate or delete real records
and there's no undo:

- `create-*` / `onboard-*` / `edit-*` / `update-*` / `offboard-*` / `bulk-upload` on driver,
  truck, trailer, consignment
- `wallet/set-default`
- `secret-management/update-access-key` (deactivate) / `delete-access-key` — safe **only** on
  a key you created yourself this session
- `webhook/.../rotate-key`, `.../status`, `.../events/.../replay`, and
  `all-user-config/my-webhook-preference` (PATCH) — these touch the account's live webhook
  integration
- Any eToll card-request, status-switch, reassignment, or vendor-transaction endpoint

For these, prefer creating disposable test records (driver/truck/trailer/consignment) and
tearing them down in the same session, rather than mutating existing shared data.
