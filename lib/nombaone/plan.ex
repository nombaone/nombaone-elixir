defmodule Nombaone.Plan do
  @moduledoc """
  What you sell — "Pro", "Starter". A plan holds the name and description; its
  prices (amount + cadence) live underneath it (`Nombaone.Plans.Prices`).

  Fields: `id` (`nbo…pln`), `name`, `description`, `status`
  (`"active" | "archived"`), `metadata`, `mode`, `created_at`, `updated_at`.
  """
  use Nombaone.Model,
    fields: [
      :domain,
      :id,
      :name,
      :description,
      :status,
      :metadata,
      :mode,
      :created_at,
      :updated_at
    ]
end
