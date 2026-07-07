defmodule Nombaone.PaymentMethods do
  @moduledoc """
  Payment methods — cards (via hosted checkout), direct-debit mandates (see
  `Nombaone.Mandates`), and virtual accounts for the transfer rail.

  Every function returns `{:ok, result}` or `{:error, %Nombaone.Error{}}` and
  has a raising `!` variant.
  """

  use Nombaone.Resource

  alias Nombaone.{CheckoutSetup, PaymentMethod, VirtualAccount}

  @doc """
  Start a hosted-checkout card capture. Card entry happens on the PCI hosted
  page — no card data ever touches your servers. The method appears as
  `setup_pending` until the customer completes checkout. Redirect them to the
  returned `checkout_link`.

  > #### Money is integer kobo {: .warning}
  >
  > `amount_in_kobo` (the validation charge) is integer kobo (₦1.00 = 100).

  ## Example

      {:ok, setup} =
        Nombaone.PaymentMethods.setup(client, %{
          customer_ref: customer.id,
          amount_in_kobo: 5_000,
          callback_url: "https://example.com/billing/return"
        })
  """
  @spec setup(Nombaone.Client.t(), map(), keyword()) ::
          {:ok, CheckoutSetup.t()} | {:error, Nombaone.Error.t()}
  def setup(client, params, opts \\ []) do
    API.request(
      client,
      %{method: :post, path: "/payment-methods/setup", body: params, options: opts},
      CheckoutSetup
    )
  end

  @doc "Raising variant of `setup/3`."
  @spec setup!(Nombaone.Client.t(), map(), keyword()) :: CheckoutSetup.t()
  def setup!(client, params, opts \\ []), do: unwrap!(setup(client, params, opts))

  @doc """
  Issue a dedicated virtual account (NUBAN) so the customer can pay by bank
  transfer. Bank transfer is a **push** rail: collection completes when the
  transfer arrives and reconciles — never treat it as instantly final.
  """
  @spec create_virtual_account(Nombaone.Client.t(), map(), keyword()) ::
          {:ok, VirtualAccount.t()} | {:error, Nombaone.Error.t()}
  def create_virtual_account(client, params, opts \\ []) do
    API.request(
      client,
      %{method: :post, path: "/payment-methods/virtual-account", body: params, options: opts},
      VirtualAccount
    )
  end

  @doc "Raising variant of `create_virtual_account/3`."
  @spec create_virtual_account!(Nombaone.Client.t(), map(), keyword()) :: VirtualAccount.t()
  def create_virtual_account!(client, params, opts \\ []),
    do: unwrap!(create_virtual_account(client, params, opts))

  @doc "Retrieve a payment method by id. Common errors: `404 PAYMENT_METHOD_NOT_FOUND`."
  @spec retrieve(Nombaone.Client.t(), String.t(), keyword()) ::
          {:ok, PaymentMethod.t()} | {:error, Nombaone.Error.t()}
  def retrieve(client, id, opts \\ []) do
    API.request(
      client,
      %{method: :get, path: "/payment-methods/#{encode_segment(id)}", options: opts},
      PaymentMethod
    )
  end

  @doc "Raising variant of `retrieve/3`."
  @spec retrieve!(Nombaone.Client.t(), String.t(), keyword()) :: PaymentMethod.t()
  def retrieve!(client, id, opts \\ []), do: unwrap!(retrieve(client, id, opts))

  @doc "List payment methods, newest first. Optional filters: `:customer_ref` (note the wire name), `:limit`, `:cursor`."
  @spec list(Nombaone.Client.t(), map(), keyword()) ::
          {:ok, Nombaone.Page.t()} | {:error, Nombaone.Error.t()}
  def list(client, params \\ %{}, opts \\ []) do
    API.list(
      client,
      %{method: :get, path: "/payment-methods", query: params, options: opts},
      PaymentMethod
    )
  end

  @doc "Raising variant of `list/3`."
  @spec list!(Nombaone.Client.t(), map(), keyword()) :: Nombaone.Page.t()
  def list!(client, params \\ %{}, opts \\ []), do: unwrap!(list(client, params, opts))

  @doc "Make this the customer's default payment method."
  @spec set_default(Nombaone.Client.t(), String.t(), keyword()) ::
          {:ok, PaymentMethod.t()} | {:error, Nombaone.Error.t()}
  def set_default(client, id, opts \\ []) do
    API.request(
      client,
      %{
        method: :post,
        path: "/payment-methods/#{encode_segment(id)}/default",
        body: %{},
        options: opts
      },
      PaymentMethod
    )
  end

  @doc "Raising variant of `set_default/3`."
  @spec set_default!(Nombaone.Client.t(), String.t(), keyword()) :: PaymentMethod.t()
  def set_default!(client, id, opts \\ []), do: unwrap!(set_default(client, id, opts))

  @doc """
  Detach a payment method. Subscriptions still billing against it will need a
  replacement (`SUBSCRIPTION_PAYMENT_METHOD_REQUIRED` at next charge otherwise).
  """
  @spec remove(Nombaone.Client.t(), String.t(), keyword()) ::
          {:ok, PaymentMethod.t()} | {:error, Nombaone.Error.t()}
  def remove(client, id, opts \\ []) do
    API.request(
      client,
      %{method: :delete, path: "/payment-methods/#{encode_segment(id)}", options: opts},
      PaymentMethod
    )
  end

  @doc "Raising variant of `remove/3`."
  @spec remove!(Nombaone.Client.t(), String.t(), keyword()) :: PaymentMethod.t()
  def remove!(client, id, opts \\ []), do: unwrap!(remove(client, id, opts))
end
