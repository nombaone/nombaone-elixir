defmodule Nombaone.BillingSettings do
  @moduledoc """
  Your org-wide billing + dunning policy — how hard and when the engine
  retries, payday bias, grace windows, and collection defaults.

  `dunning_intervals_hours` and `payday_days` are lists of integers;
  `proration_credit_policy` is `credit_next_cycle` or `none`;
  `default_collection_method` is `charge_automatically` or `send_invoice`.
  """
  use Nombaone.Model,
    fields: [
      :domain,
      :partial_collection_enabled,
      :proration_credit_policy,
      :dunning_max_attempts,
      :dunning_intervals_hours,
      :dunning_max_window_hours,
      :grace_period_hours,
      :payday_days,
      :payday_pull_forward_days,
      :payday_bias_enabled,
      :default_collection_method,
      :comms_enabled
    ]
end
