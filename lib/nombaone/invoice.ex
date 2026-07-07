defmodule Nombaone.Invoice do
  @moduledoc """
  What a billing cycle produced. You never create invoices — subscription
  cycles do; amounts are locked at finalization. All `*_in_kobo` amounts are
  integer kobo (₦1.00 = 100).

  `status` is one of `draft`, `open`, `partially_paid`, `paid`, `void`,
  `uncollectible`. `line_items` are `Nombaone.InvoiceLineItem` structs.
  """
  use Nombaone.Model,
    fields: [
      :domain,
      :id,
      :customer_id,
      :subscription_id,
      :status,
      :billing_reason,
      :subtotal_in_kobo,
      :discount_total_in_kobo,
      :credit_total_in_kobo,
      :total_in_kobo,
      :amount_due_in_kobo,
      :amount_paid_in_kobo,
      :amount_remaining_in_kobo,
      :currency,
      :period_start,
      :period_end,
      :due_date,
      {:line_items, Nombaone.InvoiceLineItem},
      :finalized_at,
      :paid_at,
      :voided_at,
      :mode,
      :created_at
    ]
end
