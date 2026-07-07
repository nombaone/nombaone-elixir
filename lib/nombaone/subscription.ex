defmodule Nombaone.SubscriptionItem do
  @moduledoc "A priced line within a subscription: `id`, `price_id`, `quantity`."
  use Nombaone.Model, fields: [:id, :price_id, :quantity]
end

defmodule Nombaone.Subscription do
  @moduledoc """
  One customer's recurring relationship with one price. The engine bills it
  every cycle, retries failures through dunning, and reports every transition
  as a webhook event.

  `status` is one of `incomplete`, `incomplete_expired`, `trialing`, `active`,
  `past_due`, `paused`, `canceled`. Involuntary churn is `status: "canceled"`
  with `cancellation_reason: "involuntary"` — there is no separate `churned`
  status (there is a `subscription.churned` event).
  """
  use Nombaone.Model,
    fields: [
      :domain,
      :id,
      :customer_id,
      :price_id,
      :status,
      :collection_method,
      :current_period_index,
      :current_period_start,
      :current_period_end,
      :trial_start,
      :trial_end,
      :cancel_at_period_end,
      :canceled_at,
      :ended_at,
      :cancellation_reason,
      :default_payment_method_id,
      {:items, Nombaone.SubscriptionItem},
      :latest_invoice_id,
      :currency,
      :mode,
      :created_at
    ]
end

defmodule Nombaone.UpcomingInvoice do
  @moduledoc """
  A preview of the next cycle's invoice — nothing is charged or stored. All
  `*_in_kobo` amounts are integer kobo (₦1.00 = 100).
  """
  use Nombaone.Model,
    fields: [
      :domain,
      :subscription_id,
      :period_index,
      :period_start,
      :period_end,
      :billing_reason,
      :subtotal_in_kobo,
      :total_in_kobo,
      :amount_due_in_kobo,
      :currency,
      {:line_items, Nombaone.InvoiceLineItem},
      :mode
    ]
end

defmodule Nombaone.SchedulePhase do
  @moduledoc "One phase of a subscription schedule: `start_index`, `price_id`, `quantity`, `consumed_at`."
  use Nombaone.Model, fields: [:start_index, :price_id, :quantity, :consumed_at]
end

defmodule Nombaone.SubscriptionSchedule do
  @moduledoc """
  A queued change that applies at a period boundary instead of mid-cycle.

  `status` is one of `active`, `released`, `canceled`. `phases` are
  `Nombaone.SchedulePhase` structs.
  """
  use Nombaone.Model,
    fields: [
      :domain,
      :id,
      :subscription_id,
      :status,
      {:phases, Nombaone.SchedulePhase},
      :mode,
      :created_at,
      :updated_at
    ]
end

defmodule Nombaone.DunningAttempt do
  @moduledoc """
  One retry in a recovery run. `status` is one of `scheduled`, `attempting`,
  `succeeded`, `rescheduled`, `card_update_required`, `exhausted`.
  """
  use Nombaone.Model,
    fields: [
      :domain,
      :id,
      :attempt_number,
      :status,
      :branch,
      :rail_key,
      :failure_reason,
      :gateway_message,
      :outcome,
      :scheduled_at,
      :executed_at,
      :next_attempt_at,
      :created_at
    ]
end

defmodule Nombaone.DunningState do
  @moduledoc """
  Where a subscription stands in recovery. `past_due` is **not** canceled —
  read `grace_access_until` before cutting a subscriber off. `attempts` are
  `Nombaone.DunningAttempt` structs.
  """
  use Nombaone.Model,
    fields: [
      :domain,
      :subscription_ref,
      :invoice_ref,
      :status,
      :attempts_used,
      :max_attempts,
      :next_attempt_at,
      :grace_access_until,
      {:attempts, Nombaone.DunningAttempt}
    ]
end
