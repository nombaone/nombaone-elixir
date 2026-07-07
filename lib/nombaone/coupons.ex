defmodule Nombaone.Coupons do
  @moduledoc """
  Coupons — discount rules you apply via `Nombaone.Customers.apply_discount/4`
  or `Nombaone.Subscriptions.apply_discount/4`.

      {:ok, coupon} =
        Nombaone.Coupons.create(client, %{
          code: "LAUNCH20",
          percent_off: 20,
          duration: "repeating",
          duration_in_cycles: 3
        })
  """

  use Nombaone.Resource

  alias Nombaone.Coupon

  @doc """
  Create a coupon. Set exactly one of `:amount_off_in_kobo` (integer kobo) or
  `:percent_off` (1–100).

  Common errors: `422 COUPON_INVALID_DEFINITION`.
  """
  @spec create(Nombaone.Client.t(), map(), keyword()) ::
          {:ok, Coupon.t()} | {:error, Nombaone.Error.t()}
  def create(client, params, opts \\ []) do
    API.request(client, %{method: :post, path: "/coupons", body: params, options: opts}, Coupon)
  end

  @doc "Raising variant of `create/3`."
  @spec create!(Nombaone.Client.t(), map(), keyword()) :: Coupon.t()
  def create!(client, params, opts \\ []), do: unwrap!(create(client, params, opts))

  @doc "Retrieve a coupon by id. Common errors: `404 COUPON_NOT_FOUND`."
  @spec retrieve(Nombaone.Client.t(), String.t(), keyword()) ::
          {:ok, Coupon.t()} | {:error, Nombaone.Error.t()}
  def retrieve(client, id, opts \\ []) do
    API.request(
      client,
      %{method: :get, path: "/coupons/#{encode_segment(id)}", options: opts},
      Coupon
    )
  end

  @doc "Raising variant of `retrieve/3`."
  @spec retrieve!(Nombaone.Client.t(), String.t(), keyword()) :: Coupon.t()
  def retrieve!(client, id, opts \\ []), do: unwrap!(retrieve(client, id, opts))

  @doc "Update a coupon's `:redeem_by`, `:max_redemptions`, or `:metadata`."
  @spec update(Nombaone.Client.t(), String.t(), map(), keyword()) ::
          {:ok, Coupon.t()} | {:error, Nombaone.Error.t()}
  def update(client, id, params, opts \\ []) do
    API.request(
      client,
      %{method: :patch, path: "/coupons/#{encode_segment(id)}", body: params, options: opts},
      Coupon
    )
  end

  @doc "Raising variant of `update/4`."
  @spec update!(Nombaone.Client.t(), String.t(), map(), keyword()) :: Coupon.t()
  def update!(client, id, params, opts \\ []), do: unwrap!(update(client, id, params, opts))

  @doc "List coupons, newest first. Optional: `:limit`, `:cursor`."
  @spec list(Nombaone.Client.t(), map(), keyword()) ::
          {:ok, Nombaone.Page.t()} | {:error, Nombaone.Error.t()}
  def list(client, params \\ %{}, opts \\ []) do
    API.list(client, %{method: :get, path: "/coupons", query: params, options: opts}, Coupon)
  end

  @doc "Raising variant of `list/3`."
  @spec list!(Nombaone.Client.t(), map(), keyword()) :: Nombaone.Page.t()
  def list!(client, params \\ %{}, opts \\ []), do: unwrap!(list(client, params, opts))
end
