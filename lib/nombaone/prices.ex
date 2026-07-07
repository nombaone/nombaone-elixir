defmodule Nombaone.Prices do
  @moduledoc """
  Prices — the amounts and cadences plans are sold at. Create and list them
  under a plan via `Nombaone.Plans.Prices`; this namespace reads and
  deactivates them directly.
  """

  use Nombaone.Resource

  alias Nombaone.Price

  @doc "Retrieve a price by id. Common errors: `404 PRICE_NOT_FOUND`."
  @spec retrieve(Nombaone.Client.t(), String.t(), keyword()) ::
          {:ok, Price.t()} | {:error, Nombaone.Error.t()}
  def retrieve(client, id, opts \\ []) do
    API.request(
      client,
      %{method: :get, path: "/prices/#{encode_segment(id)}", options: opts},
      Price
    )
  end

  @doc "Raising variant of `retrieve/3`."
  @spec retrieve!(Nombaone.Client.t(), String.t(), keyword()) :: Price.t()
  def retrieve!(client, id, opts \\ []), do: unwrap!(retrieve(client, id, opts))

  @doc """
  List prices across all plans, newest first. Optional filters: `:plan_ref`
  (note the wire name — filter one plan's prices), `:active`, `:limit`,
  `:cursor`.

  ## Example

      {:ok, page} = Nombaone.Prices.list(client, %{plan_ref: plan.id, active: true})
  """
  @spec list(Nombaone.Client.t(), map(), keyword()) ::
          {:ok, Nombaone.Page.t()} | {:error, Nombaone.Error.t()}
  def list(client, params \\ %{}, opts \\ []) do
    API.list(client, %{method: :get, path: "/prices", query: params, options: opts}, Price)
  end

  @doc "Raising variant of `list/3`."
  @spec list!(Nombaone.Client.t(), map(), keyword()) :: Nombaone.Page.t()
  def list!(client, params \\ %{}, opts \\ []), do: unwrap!(list(client, params, opts))

  @doc """
  Deactivate a price so no new subscriptions can be created against it.
  Existing subscriptions are unaffected — prices are immutable history.

  Common errors: `409 PRICE_ALREADY_INACTIVE`.
  """
  @spec deactivate(Nombaone.Client.t(), String.t(), keyword()) ::
          {:ok, Price.t()} | {:error, Nombaone.Error.t()}
  def deactivate(client, id, opts \\ []) do
    API.request(
      client,
      %{
        method: :post,
        path: "/prices/#{encode_segment(id)}/deactivate",
        body: %{},
        options: opts
      },
      Price
    )
  end

  @doc "Raising variant of `deactivate/3`."
  @spec deactivate!(Nombaone.Client.t(), String.t(), keyword()) :: Price.t()
  def deactivate!(client, id, opts \\ []), do: unwrap!(deactivate(client, id, opts))
end
