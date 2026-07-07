defmodule Nombaone.Settlements do
  @moduledoc """
  Settlements — where collected money lands, and how it leaves (refunds,
  payouts) under the escrow lock.
  """

  use Nombaone.Resource

  alias Nombaone.{Escrow, Payout, Refund, Settlement}

  @doc "Retrieve a settlement by id. Common errors: `404 SETTLEMENT_NOT_FOUND`."
  @spec retrieve(Nombaone.Client.t(), String.t(), keyword()) ::
          {:ok, Settlement.t()} | {:error, Nombaone.Error.t()}
  def retrieve(client, id, opts \\ []) do
    API.request(
      client,
      %{method: :get, path: "/settlements/#{encode_segment(id)}", options: opts},
      Settlement
    )
  end

  @doc "Raising variant of `retrieve/3`."
  @spec retrieve!(Nombaone.Client.t(), String.t(), keyword()) :: Settlement.t()
  def retrieve!(client, id, opts \\ []), do: unwrap!(retrieve(client, id, opts))

  @doc "List settlements, newest first. Optional filters: `:status`, `:limit`, `:cursor`."
  @spec list(Nombaone.Client.t(), map(), keyword()) ::
          {:ok, Nombaone.Page.t()} | {:error, Nombaone.Error.t()}
  def list(client, params \\ %{}, opts \\ []) do
    API.list(
      client,
      %{method: :get, path: "/settlements", query: params, options: opts},
      Settlement
    )
  end

  @doc "Raising variant of `list/3`."
  @spec list!(Nombaone.Client.t(), map(), keyword()) :: Nombaone.Page.t()
  def list!(client, params \\ %{}, opts \\ []), do: unwrap!(list(client, params, opts))

  @doc "Your escrow lock and available-to-withdraw balance."
  @spec retrieve_escrow(Nombaone.Client.t(), keyword()) ::
          {:ok, Escrow.t()} | {:error, Nombaone.Error.t()}
  def retrieve_escrow(client, opts \\ []) do
    API.request(client, %{method: :get, path: "/settlements/escrow", options: opts}, Escrow)
  end

  @doc "Raising variant of `retrieve_escrow/2`."
  @spec retrieve_escrow!(Nombaone.Client.t(), keyword()) :: Escrow.t()
  def retrieve_escrow!(client, opts \\ []), do: unwrap!(retrieve_escrow(client, opts))

  @doc """
  Refund a settlement's tenant share. The platform fee is never refunded.
  Optional `:amount_in_kobo` (defaults to the full remaining refundable amount).

  **Money moves here.** The SDK sends an `Idempotency-Key` automatically; pass
  your own stable `idempotency_key:` so a retry from a *new process* cannot
  refund twice.

  Common errors: `409 REFUND_ALREADY_REFUNDED`, `422 REFUND_AMOUNT_EXCEEDS_NET`.
  """
  @spec refund(Nombaone.Client.t(), String.t(), map(), keyword()) ::
          {:ok, Refund.t()} | {:error, Nombaone.Error.t()}
  def refund(client, id, params \\ %{}, opts \\ []) do
    API.request(
      client,
      %{
        method: :post,
        path: "/settlements/#{encode_segment(id)}/refund",
        body: params,
        options: opts
      },
      Refund
    )
  end

  @doc "Raising variant of `refund/4`."
  @spec refund!(Nombaone.Client.t(), String.t(), map(), keyword()) :: Refund.t()
  def refund!(client, id, params \\ %{}, opts \\ []),
    do: unwrap!(refund(client, id, params, opts))

  @doc """
  Withdraw settled funds to your bank account.

  > #### Pass your own idempotency key {: .warning}
  >
  > **Money moves here, and the `Idempotency-Key` doubles as the payout's
  > durable `merchant_tx_ref`.** Always pass an explicit, stable
  > `idempotency_key:` (e.g. your own payout id) — an auto-generated key
  > protects SDK-level retries, but a brand-new process retrying with a fresh
  > key would create a **second payout**.

  Common errors: `409 ESCROW_LOCKED`, `422 PAYOUT_EXCEEDS_AVAILABLE`.

  ## Example

      {:ok, payout} =
        Nombaone.Settlements.create_payout(
          client,
          %{amount_in_kobo: 5_000_000, bank_code: "058", account_number: "0123456789"},
          idempotency_key: "payout-\#{my_payout_row.id}"
        )
  """
  @spec create_payout(Nombaone.Client.t(), map(), keyword()) ::
          {:ok, Payout.t()} | {:error, Nombaone.Error.t()}
  def create_payout(client, params, opts \\ []) do
    API.request(
      client,
      %{method: :post, path: "/settlements/payout", body: params, options: opts},
      Payout
    )
  end

  @doc "Raising variant of `create_payout/3`."
  @spec create_payout!(Nombaone.Client.t(), map(), keyword()) :: Payout.t()
  def create_payout!(client, params, opts \\ []), do: unwrap!(create_payout(client, params, opts))
end
