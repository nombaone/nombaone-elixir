defmodule Nombaone.Metrics do
  @moduledoc "Metrics — MRR, churn, and the dunning funnel, computed from the ledger on read."

  use Nombaone.Resource

  alias Nombaone.BillingMetrics

  @doc """
  Billing KPIs over a window (defaults to a recent window server-side). Optional
  `:from` / `:to` (ISO-8601 date-times).

  ## Example

      {:ok, metrics} = Nombaone.Metrics.billing(client)
      IO.puts("MRR ₦\#{metrics.mrr_in_kobo / 100}")
  """
  @spec billing(Nombaone.Client.t(), map(), keyword()) ::
          {:ok, BillingMetrics.t()} | {:error, Nombaone.Error.t()}
  def billing(client, params \\ %{}, opts \\ []) do
    API.request(
      client,
      %{method: :get, path: "/metrics/billing", query: params, options: opts},
      BillingMetrics
    )
  end

  @doc "Raising variant of `billing/3`."
  @spec billing!(Nombaone.Client.t(), map(), keyword()) :: BillingMetrics.t()
  def billing!(client, params \\ %{}, opts \\ []), do: unwrap!(billing(client, params, opts))
end
