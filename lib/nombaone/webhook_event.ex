defmodule Nombaone.WebhookEvent.Ref do
  @moduledoc """
  The underlying domain event carried by a delivery: `id` (`nbo…evt` — the
  **dedupe key**), `type`, and `created_at`.
  """
  use Nombaone.Model, fields: [:id, :type, :created_at]
end

defmodule Nombaone.WebhookEvent do
  @moduledoc """
  A verified, parsed webhook delivery.

  Fields:

    * `id` — the delivery reference (`nbo…whd`), unique per attempt-target.
    * `type` — the event type, e.g. `"invoice.paid"`. Pattern-match on it.
    * `event` — a `Nombaone.WebhookEvent.Ref` — the underlying domain event.
      **Dedupe on `event.event.id`** (`nbo…evt`); delivery is at-least-once.
    * `data` — the event payload, a map with the wire's camelCase string keys,
      passed through verbatim (its shape depends on `type`).

  ## Handling an event

      case event.type do
        "invoice.paid" -> unlock(event.data["reference"])
        "invoice.action_required" -> email(event.data["checkoutLink"])
        "invoice.payment_failed" -> note(event.data["reason"])
        _ -> :ok
      end

  The type list is **open** — a type this SDK version does not know still parses.
  See `types/0` for the documented catalog.
  """
  use Nombaone.Model, fields: [:id, :type, {:event, Nombaone.WebhookEvent.Ref}, :data]

  # The public catalog (vendored from the platform's webhook-events source).
  # Scaffold `example.*` types are omitted here but still parse (open union).
  @types ~w(
    customer.created
    customer.updated
    coupon.created
    discount.created
    discount.removed
    plan.created
    plan.updated
    plan.archived
    price.created
    price.deactivated
    subscription.created
    subscription.updated
    subscription.trial_will_end
    subscription.activated
    subscription.paused
    subscription.resumed
    subscription.canceled
    subscription.churned
    invoice.created
    invoice.finalized
    invoice.paid
    invoice.payment_failed
    invoice.payment_partially_collected
    invoice.payment_recovered
    invoice.action_required
    invoice.voided
    payment_method.attached
    payment_method.updated
    payment_method.expiring
    settlement.created
    settlement.refunded
    settlement.payout_created
  )

  @doc "The documented webhook event types (32). The wire may emit others; those still parse."
  @spec types() :: [String.t()]
  def types, do: @types
end
