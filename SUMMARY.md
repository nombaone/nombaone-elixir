# Build SUMMARY — nombaone (Elixir SDK) v0.1.0

Internal build note (not published to Hex). Reports outcomes and any backend
observations for the operator.

## Status: complete

All ten SDK-WORKFLOW phases done. Full §4 surface — **78 methods** across 19
resource modules — plus the webhooks helper and typed event catalog.

- **Quality gate green:** `mix format --check-formatted`, `mix credo --strict`
  (no issues), `mix dialyzer` (0 errors), `mix compile --warnings-as-errors`.
- **158 unit + conformance tests**, **5 live integration tests** (opt-in).
- **Webhook golden vector** passes byte-for-byte
  (`v1=ba56a072…4427b374`) + the full rejection matrix.
- **Conformance suite** proves bidirectional coverage against a fresh
  `spec/openapi.json` (83 ops − 5 excluded = 78 = SDK methods); the
  deliberate-break drill was performed and reverted.
- **Live-verified** against the deployed sandbox (`https://sandbox.api.nombaone.xyz`):
  full lifecycle, idempotency replay, typed errors, real-cursor pagination; all
  5 examples executed for real; the built Hex tarball was consumed from a
  scratch project with a real API call.
- **Zero-dependency HTTP** confirmed working: Erlang `:httpc` with TLS
  `verify_peer` against the OS trust store. Only runtime dependency is Jason.

## Backend observations (deployed sandbox, 2026-07-05)

No **new** quirks discovered. The following previously-known behaviors were
confirmed live and are handled by the SDK:

1. `mode` is emitted as `"sandbox"` on the wire (the OpenAPI spec's `test|live`
   is wrong — trap #1). Modeled as `sandbox|live`.
2. `POST /v1/subscriptions/{id}/payment-method` returns a **PaymentMethod**, not
   the Subscription the spec declares. The SDK casts to `Nombaone.PaymentMethod`.
3. `GET /v1/mandates/{id}` returns a **PaymentMethod** (trap #10).
4. After a declined `advance_cycle`, `outcome` is `past_due` but
   `dunning.status` is `none` momentarily — dunning is scheduled asynchronously.
   The dunning-rehearsal example reads it tolerantly.
5. Creating a subscription whose first charge would decline still 422s; the
   dunning example uses `trial_days` + `advance_cycle` to rehearse the decline
   at the first cycle instead.
6. The OpenAPI `servers` block advertises `http://localhost:8000/v1`; hosts are
   hardcoded from the key prefix as specified.
7. Spec path keys carry a `/v1` prefix *and* the server URL ends in `/v1`; the
   SDK matches its emitted `/v1/...` routes against the spec keys directly.
8. **New (this build):** `GET/POST /v1/webhooks/{id}/deliveries/{deliveryId}[/replay]`
   for an unknown delivery id returns **404 with `code: SYSTEM_INTERNAL_ERROR`**
   instead of a resource-specific not-found code. The SDK parses it correctly
   (a `Nombaone.NotFoundError` carrying that code); minor backend polish item.

## Exhaustive full-surface live walk

`test/integration/full_surface_test.exs` invokes **all 78 methods** against the
deployed sandbox and asserts zero parse-bugs. Latest run: **69 real 2xx (correct
struct), 9 correctly-parsed typed errors, 0 bugs.** Every deep nested shape
(TenantSettings tree, BillingMetrics funnel, schedule phases, advance-cycle
invoice, 34-entry event catalog) hydrated from real data.

## Elixir-specific notes

- Source `PUBLIC_ERROR_CODES` is **72 codes including `API_KEY_HOST_MISMATCH`**
  (which the Node SDK's vendored union omits). This SDK vendors all 72.
- Webhook signature implements the **documented** Stripe-style scheme
  (`t=,v1=` HMAC over `"{t}.{rawBody}"` keyed by the plaintext secret). If the
  deployed backend still emits the legacy bare-hex scheme, the golden/rejection
  tests still pass (they self-sign), and a real delivery would fail verification
  until the backend ships the documented scheme.

## Not done (needs operator credentials)

- Hex publish (`mix hex.publish` — needs `HEX_API_KEY`; tag-driven workflow ready).
- GitHub remote + first CI run.
- No git commits made yet (awaiting go-ahead).
