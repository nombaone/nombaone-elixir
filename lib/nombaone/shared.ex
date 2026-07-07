defmodule Nombaone.Discount do
  @moduledoc """
  A coupon *applied* to a customer or subscription (the application, not the
  coupon itself).

  Fields: `id` (`nbo…dsc`), `coupon_id`, `customer_id`, `subscription_id`,
  `status` (`"active" | "ended"`), `cycles_remaining` (cycles left for a
  `repeating` coupon; `nil` for `once`/`forever`), `start_at`, `end_at`,
  `mode`, `created_at`, and the raw wire map under `__raw__`.
  """
  use Nombaone.Model,
    fields: [
      :domain,
      :id,
      :coupon_id,
      :customer_id,
      :subscription_id,
      :status,
      :cycles_remaining,
      :start_at,
      :end_at,
      :mode,
      :created_at
    ]
end

defmodule Nombaone.DomainEvent do
  @moduledoc """
  An entry in the append-only domain-event log — the audit trail behind every
  webhook.

  `payload` carries the same `data` your endpoints receive, verbatim. `id`
  (`nbo…evt`) is the id webhook receivers dedupe on.
  """
  use Nombaone.Model, fields: [:domain, :id, :type, :payload, :created_at]
end

defmodule Nombaone.InvoiceLineItem do
  @moduledoc """
  One line on an invoice. `amount_in_kobo` is integer kobo (₦1.00 = 100) and is
  negative for discount and credit lines. `kind` is one of `subscription`,
  `proration`, `discount`, `credit`, `adjustment`.
  """
  use Nombaone.Model, fields: [:id, :kind, :description, :amount_in_kobo, :quantity]
end
