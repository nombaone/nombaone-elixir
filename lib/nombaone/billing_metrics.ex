defmodule Nombaone.DunningFunnel do
  @moduledoc "Recovery funnel counts inside a metrics window."
  use Nombaone.Model,
    fields: [
      :scheduled,
      :attempting,
      :card_update_required,
      :rescheduled,
      :succeeded,
      :exhausted
    ]
end

defmodule Nombaone.BillingMetrics do
  @moduledoc """
  Billing KPIs, computed from the ledger on read — never stored, never stale.
  `mrr_in_kobo` is monthly recurring revenue in integer kobo. `dunning_funnel`
  is a `Nombaone.DunningFunnel`.
  """
  use Nombaone.Model,
    fields: [
      :domain,
      :mrr_in_kobo,
      :active_count,
      :voluntary_churn,
      :involuntary_churn,
      :failed_charge_rate,
      :dunning_recovery_rate,
      {:dunning_funnel, Nombaone.DunningFunnel},
      :window_from,
      :window_to
    ]
end
