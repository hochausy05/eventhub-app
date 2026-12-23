# Polar Sandbox

EventHub uses Polar Sandbox for test card checkout, with VNPay Sandbox retained as a fallback. Neither is configured for real payments. The old simulated booking button remains separate and does not require a payment.

## Configuration

- `POLAR_ACCESS_TOKEN` is a Supabase Edge Function secret for the Sandbox organization. Production tokens do not work in Sandbox. It needs `checkouts:write`; initial provisioning also needs organization/product/webhook permissions.
- The Sandbox product ID and webhook endpoint ID are stored in `eventhub_private.polar_sandbox_config`. The webhook signing secret is encrypted in Supabase Vault. Only service-role functions can read them; they are not shipped to Flutter or committed.
- Webhook URL: `https://orjrelpvyicjagopsylf.supabase.co/functions/v1/polar-webhook`. It expects `order.paid`, Raw format, API version `2026-10` and uses Polar's SDK to verify signatures. A checkout return is informational and cannot issue a ticket.
- Checkout accepts VND and validates the event price server-side. Polar Sandbox required a minimum of 20,000 VND during testing. Discounts are disabled for this flow. The order's product, checkout, amount, currency and paid status must match the reserved order.

## Rollback and late payment

The primary checkout button is Polar Sandbox. VNPay Sandbox remains available as a fallback on checkout; its code, data, IPN and secrets are separate. To build without Polar UI, use `--dart-define=ENABLE_POLAR_SANDBOX=false`; VNPay remains available. Existing builds need to be rebuilt to pick up that flag.

EventHub holds tickets for 15 minutes, while a Polar checkout may stay open longer. A successful webhook after a hold expires or is cancelled is marked `needs_review` and does not automatically issue a ticket. Do not pay an old checkout after the hold expires. Contact an administrator for reconciliation. Unfinished holds are released by `eventhub-polar-expire`.

Do not run `supabase db push` wholesale: an earlier synchronization migration remains deliberately pending and unrelated migration history needs reconciliation. Deploy only reviewed migrations and functions individually.

## Sandbox test on 23/12/2026

Two 20,000 VND Sandbox QA purchases were completed with Polar's published test card. Both returned to EventHub, received a verified `order.paid`, changed to `paid`, and created two QA tickets each. The QA tickets remain in the test account and affect the QA event's inventory. No real payment was made.

The local SQL tests cover inventory, RLS, amount and checkout matching, and idempotent completion. Node tests cover checkout creation, webhook validation paths and admin-only provisioning. These tests do not prove production suitability or the Android deep link on a physical device.

Polar's acceptable-use policy lists ticket sales for closer review and prohibits some marketplace models. Confirm eligibility with Polar before considering live use. See https://polar.sh/legal/acceptable-use-policy.
