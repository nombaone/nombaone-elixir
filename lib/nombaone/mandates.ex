defmodule Nombaone.Mandates do
  @moduledoc """
  Direct-debit mandates (NIBSS). Creation is **asynchronous**: the mandate
  starts `consent_pending` and activates only after the customer authorizes it
  with their bank — the engine fires `payment_method.attached` /
  `payment_method.updated`. Don't poll; listen for the webhook, and don't charge
  before it's active (`MANDATE_NOT_ACTIVE` / `MANDATE_CONSENT_PENDING`).
  """

  use Nombaone.Resource

  alias Nombaone.{MandateSetup, PaymentMethod}

  @doc """
  Create a mandate. This provisions money-moving consent, so the SDK sends an
  `Idempotency-Key` automatically.

  > #### Money is integer kobo {: .warning}
  >
  > `max_amount_in_kobo` (the hard per-debit ceiling) is integer kobo.

  ## Example

      {:ok, mandate} =
        Nombaone.Mandates.create(client, %{
          customer_ref: customer.id,
          customer_account_number: "0123456789",
          bank_code: "058",
          customer_name: "Ada Lovelace",
          customer_account_name: "Ada Lovelace",
          customer_phone_number: "+2348012345678",
          customer_address: "1 Marina, Lagos",
          narration: "Acme Pro subscription",
          max_amount_in_kobo: 500_000
        })

      # Relay mandate.consent_instruction to the customer, then wait for the webhook.
  """
  @spec create(Nombaone.Client.t(), map(), keyword()) ::
          {:ok, MandateSetup.t()} | {:error, Nombaone.Error.t()}
  def create(client, params, opts \\ []) do
    API.request(
      client,
      %{method: :post, path: "/mandates", body: params, options: opts},
      MandateSetup
    )
  end

  @doc "Raising variant of `create/3`."
  @spec create!(Nombaone.Client.t(), map(), keyword()) :: MandateSetup.t()
  def create!(client, params, opts \\ []), do: unwrap!(create(client, params, opts))

  @doc """
  Check a mandate's current standing. Returns the underlying **payment method**
  (its `status` moves `consent_pending` → `active`) — not a mandate object.
  """
  @spec retrieve(Nombaone.Client.t(), String.t(), keyword()) ::
          {:ok, PaymentMethod.t()} | {:error, Nombaone.Error.t()}
  def retrieve(client, id, opts \\ []) do
    API.request(
      client,
      %{method: :get, path: "/mandates/#{encode_segment(id)}", options: opts},
      PaymentMethod
    )
  end

  @doc "Raising variant of `retrieve/3`."
  @spec retrieve!(Nombaone.Client.t(), String.t(), keyword()) :: PaymentMethod.t()
  def retrieve!(client, id, opts \\ []), do: unwrap!(retrieve(client, id, opts))
end
