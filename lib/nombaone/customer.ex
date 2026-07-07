defmodule Nombaone.Customer do
  @moduledoc """
  A subscriber — the person or business you bill.

  Fields: `id` (`nbo…cus`), `email` (unique within your organization and
  environment), `name`, `phone` (or `nil`), `metadata`, `mode`, `created_at`,
  `updated_at`, and the raw wire map under `__raw__`.
  """
  use Nombaone.Model,
    fields: [:domain, :id, :email, :name, :phone, :metadata, :mode, :created_at, :updated_at]
end

defmodule Nombaone.CreditGrant do
  @moduledoc """
  A grant of credit that future invoices draw down before charging any rail.

  `amount_in_kobo` is the original grant and `remaining_in_kobo` what is left,
  both integer kobo (₦1.00 = 100). `source` is one of `downgrade_proration`,
  `manual`, `goodwill`, `coupon`. `voided_at` is set once the grant is voided.
  """
  use Nombaone.Model,
    fields: [
      :domain,
      :id,
      :customer_id,
      :amount_in_kobo,
      :remaining_in_kobo,
      :source,
      :source_reference,
      :mode,
      :voided_at,
      :created_at
    ]
end

defmodule Nombaone.CreditBalance do
  @moduledoc """
  A customer's live credit position: the total `balance_in_kobo` (integer kobo)
  plus the `grants` behind it.
  """
  use Nombaone.Model,
    fields: [:domain, :customer_id, :balance_in_kobo, {:grants, Nombaone.CreditGrant}]
end
