defmodule Nombaone.WebhookEndpoint do
  @moduledoc """
  A URL you registered to receive signed event deliveries. `enabled_events` is
  the list of event types fanned out to this endpoint (`["*"]` means
  everything). Only the `signing_secret_prefix` is shown here — the full secret
  is returned once, at create/rotate.
  """
  use Nombaone.Model,
    fields: [
      :domain,
      :id,
      :url,
      :enabled_events,
      :signing_secret_prefix,
      :disabled_at,
      :created_at
    ]
end

defmodule Nombaone.WebhookEndpointWithSecret do
  @moduledoc """
  Returned by `Nombaone.WebhookEndpoints.create/3` only — the one time the full
  `signing_secret` is visible. Store it immediately; it is not recoverable
  later (only rotatable).
  """
  use Nombaone.Model,
    fields: [
      :domain,
      :id,
      :url,
      :enabled_events,
      :signing_secret_prefix,
      :signing_secret,
      :disabled_at,
      :created_at
    ]
end

defmodule Nombaone.RotatedWebhookSecret do
  @moduledoc "Returned by `Nombaone.WebhookEndpoints.rotate_secret/3` — the new `signing_secret`, shown exactly once."
  use Nombaone.Model, fields: [:domain, :id, :signing_secret, :signing_secret_prefix]
end

defmodule Nombaone.WebhookDelivery do
  @moduledoc """
  One attempt-tracked delivery of an event to one endpoint. `status` is one of
  `pending`, `succeeded`, `failed`, `dead`. `event_id` (`nbo…evt`) is the dedupe
  key.
  """
  use Nombaone.Model,
    fields: [
      :domain,
      :id,
      :event_type,
      :endpoint_id,
      :event_id,
      :status,
      :attempts,
      :next_attempt_at,
      :last_attempt_at,
      :response_status,
      :replayed_at,
      :replay_count,
      :created_at
    ]
end
