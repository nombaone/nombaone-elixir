defmodule Nombaone.Organization do
  @moduledoc """
  Organization settings — configuration, not a billing object. Billing +
  dunning policy lives under `Nombaone.Organization.Billing`.
  """

  use Nombaone.Resource

  alias Nombaone.TenantSettings

  @doc "Read org-level settings (limits, settlement mode, branding, statuses)."
  @spec retrieve(Nombaone.Client.t(), keyword()) ::
          {:ok, TenantSettings.t()} | {:error, Nombaone.Error.t()}
  def retrieve(client, opts \\ []) do
    API.request(client, %{method: :get, path: "/organization", options: opts}, TenantSettings)
  end

  @doc "Raising variant of `retrieve/2`."
  @spec retrieve!(Nombaone.Client.t(), keyword()) :: TenantSettings.t()
  def retrieve!(client, opts \\ []), do: unwrap!(retrieve(client, opts))

  @doc """
  Update tenant-editable settings (`:monthly_request_quota`, `:settlement_mode`,
  `:branding`). At least one field is required. PUT semantics; rate limits are
  operator-set (not here).
  """
  @spec update(Nombaone.Client.t(), map(), keyword()) ::
          {:ok, TenantSettings.t()} | {:error, Nombaone.Error.t()}
  def update(client, params, opts \\ []) do
    API.request(
      client,
      %{method: :put, path: "/organization", body: params, options: opts},
      TenantSettings
    )
  end

  @doc "Raising variant of `update/3`."
  @spec update!(Nombaone.Client.t(), map(), keyword()) :: TenantSettings.t()
  def update!(client, params, opts \\ []), do: unwrap!(update(client, params, opts))
end

defmodule Nombaone.Organization.Billing do
  @moduledoc "Billing + dunning policy under `/organization/billing`."

  use Nombaone.Resource

  alias Nombaone.BillingSettings

  @doc "Read the org's billing + dunning policy."
  @spec retrieve(Nombaone.Client.t(), keyword()) ::
          {:ok, BillingSettings.t()} | {:error, Nombaone.Error.t()}
  def retrieve(client, opts \\ []) do
    API.request(
      client,
      %{method: :get, path: "/organization/billing", options: opts},
      BillingSettings
    )
  end

  @doc "Raising variant of `retrieve/2`."
  @spec retrieve!(Nombaone.Client.t(), keyword()) :: BillingSettings.t()
  def retrieve!(client, opts \\ []), do: unwrap!(retrieve(client, opts))

  @doc """
  Update the billing policy. PUT semantics, but only supplied keys change.

  ## Example

      {:ok, settings} =
        Nombaone.Organization.Billing.update(client, %{
          payday_bias_enabled: true,
          payday_days: [25, 28, 30]
        })
  """
  @spec update(Nombaone.Client.t(), map(), keyword()) ::
          {:ok, BillingSettings.t()} | {:error, Nombaone.Error.t()}
  def update(client, params, opts \\ []) do
    API.request(
      client,
      %{method: :put, path: "/organization/billing", body: params, options: opts},
      BillingSettings
    )
  end

  @doc "Raising variant of `update/3`."
  @spec update!(Nombaone.Client.t(), map(), keyword()) :: BillingSettings.t()
  def update!(client, params, opts \\ []), do: unwrap!(update(client, params, opts))
end
