defmodule Nombaone.Plans do
  @moduledoc """
  Plans — your catalog. Prices (amount + cadence) nest underneath a plan via
  `Nombaone.Plans.Prices`.

  Every function returns `{:ok, result}` or `{:error, %Nombaone.Error{}}` and
  has a raising `!` variant.

      {:ok, plan} = Nombaone.Plans.create(client, %{name: "Pro"})

      {:ok, price} =
        Nombaone.Plans.Prices.create(client, plan.id, %{unit_amount_in_kobo: 250_000, interval: "month"})
  """

  use Nombaone.Resource

  alias Nombaone.Plan

  @doc """
  Create a plan.

  Common errors: `409 PLAN_NAME_TAKEN`.

  ## Example

      {:ok, plan} = Nombaone.Plans.create(client, %{name: "Pro", description: "Everything"})
  """
  @spec create(Nombaone.Client.t(), map(), keyword()) ::
          {:ok, Plan.t()} | {:error, Nombaone.Error.t()}
  def create(client, params, opts \\ []) do
    API.request(client, %{method: :post, path: "/plans", body: params, options: opts}, Plan)
  end

  @doc "Raising variant of `create/3`."
  @spec create!(Nombaone.Client.t(), map(), keyword()) :: Plan.t()
  def create!(client, params, opts \\ []), do: unwrap!(create(client, params, opts))

  @doc """
  Retrieve a plan by id. Common errors: `404 PLAN_NOT_FOUND`.
  """
  @spec retrieve(Nombaone.Client.t(), String.t(), keyword()) ::
          {:ok, Plan.t()} | {:error, Nombaone.Error.t()}
  def retrieve(client, id, opts \\ []) do
    API.request(
      client,
      %{method: :get, path: "/plans/#{encode_segment(id)}", options: opts},
      Plan
    )
  end

  @doc "Raising variant of `retrieve/3`."
  @spec retrieve!(Nombaone.Client.t(), String.t(), keyword()) :: Plan.t()
  def retrieve!(client, id, opts \\ []), do: unwrap!(retrieve(client, id, opts))

  @doc "Update a plan's mutable fields (`:name`, `:description`, `:metadata`). Pass `description: nil` to clear it."
  @spec update(Nombaone.Client.t(), String.t(), map(), keyword()) ::
          {:ok, Plan.t()} | {:error, Nombaone.Error.t()}
  def update(client, id, params, opts \\ []) do
    API.request(
      client,
      %{method: :patch, path: "/plans/#{encode_segment(id)}", body: params, options: opts},
      Plan
    )
  end

  @doc "Raising variant of `update/4`."
  @spec update!(Nombaone.Client.t(), String.t(), map(), keyword()) :: Plan.t()
  def update!(client, id, params, opts \\ []), do: unwrap!(update(client, id, params, opts))

  @doc "List plans, newest first. Optional filters: `:status` (active or archived), `:limit`, `:cursor`."
  @spec list(Nombaone.Client.t(), map(), keyword()) ::
          {:ok, Nombaone.Page.t()} | {:error, Nombaone.Error.t()}
  def list(client, params \\ %{}, opts \\ []) do
    API.list(client, %{method: :get, path: "/plans", query: params, options: opts}, Plan)
  end

  @doc "Raising variant of `list/3`."
  @spec list!(Nombaone.Client.t(), map(), keyword()) :: Nombaone.Page.t()
  def list!(client, params \\ %{}, opts \\ []), do: unwrap!(list(client, params, opts))

  @doc """
  Archive a plan — it stops being subscribable but its history stays.

  Common errors: `409 PLAN_ALREADY_ARCHIVED`, `409 PLAN_HAS_ACTIVE_SUBSCRIBERS`
  (migrate or cancel those subscriptions first).
  """
  @spec archive(Nombaone.Client.t(), String.t(), keyword()) ::
          {:ok, Plan.t()} | {:error, Nombaone.Error.t()}
  def archive(client, id, opts \\ []) do
    API.request(
      client,
      %{method: :post, path: "/plans/#{encode_segment(id)}/archive", body: %{}, options: opts},
      Plan
    )
  end

  @doc "Raising variant of `archive/3`."
  @spec archive!(Nombaone.Client.t(), String.t(), keyword()) :: Plan.t()
  def archive!(client, id, opts \\ []), do: unwrap!(archive(client, id, opts))
end

defmodule Nombaone.Plans.Prices do
  @moduledoc """
  Prices nested under a plan — create and list. Read and deactivate prices
  directly via `Nombaone.Prices`.
  """

  use Nombaone.Resource

  alias Nombaone.Price

  @doc """
  Create a price under a plan. Prices are immutable once created.

  > #### Money is integer kobo {: .warning}
  >
  > `unit_amount_in_kobo` is integer **kobo** — `250_000` is ₦2,500.00.

  ## Example

      {:ok, price} =
        Nombaone.Plans.Prices.create(client, plan.id, %{
          unit_amount_in_kobo: 250_000,
          interval: "month"
        })
  """
  @spec create(Nombaone.Client.t(), String.t(), map(), keyword()) ::
          {:ok, Price.t()} | {:error, Nombaone.Error.t()}
  def create(client, plan_id, params, opts \\ []) do
    API.request(
      client,
      %{
        method: :post,
        path: "/plans/#{encode_segment(plan_id)}/prices",
        body: params,
        options: opts
      },
      Price
    )
  end

  @doc "Raising variant of `create/4`."
  @spec create!(Nombaone.Client.t(), String.t(), map(), keyword()) :: Price.t()
  def create!(client, plan_id, params, opts \\ []),
    do: unwrap!(create(client, plan_id, params, opts))

  @doc "List a plan's prices, newest first."
  @spec list(Nombaone.Client.t(), String.t(), map(), keyword()) ::
          {:ok, Nombaone.Page.t()} | {:error, Nombaone.Error.t()}
  def list(client, plan_id, params \\ %{}, opts \\ []) do
    API.list(
      client,
      %{
        method: :get,
        path: "/plans/#{encode_segment(plan_id)}/prices",
        query: params,
        options: opts
      },
      Price
    )
  end

  @doc "Raising variant of `list/4`."
  @spec list!(Nombaone.Client.t(), String.t(), map(), keyword()) :: Nombaone.Page.t()
  def list!(client, plan_id, params \\ %{}, opts \\ []),
    do: unwrap!(list(client, plan_id, params, opts))
end
