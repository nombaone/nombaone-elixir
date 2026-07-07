defmodule Nombaone.Price do
  @moduledoc """
  How much a plan costs per billing interval. Prices are **immutable** once
  created — to change pricing, create a new price and deactivate the old one.
  Existing subscriptions keep the price they were sold at.

  `unit_amount_in_kobo` is integer kobo (₦1.00 = 100). `interval` is one of
  `day`, `week`, `month`, `year`.
  """
  use Nombaone.Model,
    fields: [
      :domain,
      :id,
      :plan_id,
      :unit_amount_in_kobo,
      :currency,
      :interval,
      :interval_count,
      :usage_type,
      :billing_scheme,
      :trial_period_days,
      :active,
      :metadata,
      :mode,
      :created_at
    ]
end
