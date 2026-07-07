defmodule Nombaone.AdvanceCycleResult do
  @moduledoc """
  What forcing one billing cycle produced. `outcome` is the cycle's billing
  result (`paid` | `past_due` | `pending` | `open`); `invoice` is the
  `Nombaone.Invoice` the cycle produced.
  """
  use Nombaone.Model,
    fields: [:domain, :subscription_id, :outcome, {:invoice, Nombaone.Invoice}]
end

defmodule Nombaone.WebhookSimulation do
  @moduledoc "The minted event (`event`, `type`) and how many endpoint deliveries fired (`delivered_count`)."
  use Nombaone.Model, fields: [:domain, :event, :type, :delivered_count]
end

defmodule Nombaone.Sandbox do
  @moduledoc """
  **Sandbox only.** Simulation instruments that make billing outcomes happen on
  demand — no cron waits, no real cards. These endpoints exist only on the
  sandbox deployment; calling them with a live key raises `ArgumentError`
  **locally, before any network request**.
  """

  use Nombaone.Resource

  alias Nombaone.{AdvanceCycleResult, PaymentMethod, WebhookSimulation}

  @doc """
  **Sandbox only.** Mint a ready, chargeable test payment method whose
  `:behavior` decides every future charge outcome deterministically
  (`success`, `decline_insufficient_funds`, `decline_expired_card`,
  `decline_do_not_honor`, `requires_otp`). `:kind` is `card` (default) or
  `mandate`.

  ## Example

      {:ok, method} =
        Nombaone.Sandbox.create_payment_method(client, %{
          customer_id: customer.id,
          behavior: "decline_insufficient_funds"
        })
  """
  @spec create_payment_method(Nombaone.Client.t(), map(), keyword()) ::
          {:ok, PaymentMethod.t()} | {:error, Nombaone.Error.t()}
  def create_payment_method(client, params, opts \\ []) do
    assert_sandbox!(client)

    API.request(
      client,
      %{method: :post, path: "/sandbox/payment-methods", body: params, options: opts},
      PaymentMethod
    )
  end

  @doc "Raising variant of `create_payment_method/3`."
  @spec create_payment_method!(Nombaone.Client.t(), map(), keyword()) :: PaymentMethod.t()
  def create_payment_method!(client, params, opts \\ []),
    do: unwrap!(create_payment_method(client, params, opts))

  @doc """
  **Sandbox only.** The test clock: run the subscription's next billing cycle
  right now, through the real engine — invoice, charge, ledger, webhooks and all.

  ## Example

      {:ok, result} = Nombaone.Sandbox.advance_cycle(client, subscription.id)
      result.outcome            # => "paid"
      result.invoice.total_in_kobo
  """
  @spec advance_cycle(Nombaone.Client.t(), String.t(), keyword()) ::
          {:ok, AdvanceCycleResult.t()} | {:error, Nombaone.Error.t()}
  def advance_cycle(client, subscription_id, opts \\ []) do
    assert_sandbox!(client)

    API.request(
      client,
      %{
        method: :post,
        path: "/sandbox/subscriptions/#{encode_segment(subscription_id)}/advance-cycle",
        body: %{},
        options: opts
      },
      AdvanceCycleResult
    )
  end

  @doc "Raising variant of `advance_cycle/3`."
  @spec advance_cycle!(Nombaone.Client.t(), String.t(), keyword()) :: AdvanceCycleResult.t()
  def advance_cycle!(client, subscription_id, opts \\ []),
    do: unwrap!(advance_cycle(client, subscription_id, opts))

  @doc """
  **Sandbox only.** Emit a real, signed catalog event to your registered
  endpoints — the genuine pipeline (real secret, real signature, real retries),
  not a mock. `:type` is any catalog event type; `:payload` shapes the
  delivery's `data`.

  ## Example

      {:ok, _} =
        Nombaone.Sandbox.simulate_webhook(client, %{
          type: "invoice.payment_failed",
          payload: %{reference: invoice.id, reason: "insufficient_funds"}
        })
  """
  @spec simulate_webhook(Nombaone.Client.t(), map(), keyword()) ::
          {:ok, WebhookSimulation.t()} | {:error, Nombaone.Error.t()}
  def simulate_webhook(client, params, opts \\ []) do
    assert_sandbox!(client)

    API.request(
      client,
      %{method: :post, path: "/sandbox/webhooks/simulate", body: params, options: opts},
      WebhookSimulation
    )
  end

  @doc "Raising variant of `simulate_webhook/3`."
  @spec simulate_webhook!(Nombaone.Client.t(), map(), keyword()) :: WebhookSimulation.t()
  def simulate_webhook!(client, params, opts \\ []),
    do: unwrap!(simulate_webhook(client, params, opts))

  defp assert_sandbox!(%Nombaone.Client{mode: :live}) do
    raise ArgumentError,
          "Nombaone.Sandbox.* only works with a sandbox key (nbo_sandbox_…) — the " <>
            "/v1/sandbox endpoints do not exist on the live API. Use your sandbox key to " <>
            "rehearse, then go live without the sandbox calls."
  end

  defp assert_sandbox!(_client), do: :ok
end
