defmodule Nombaone.Integration.LiveSandboxTest do
  @moduledoc """
  Opt-in live suite. Excluded from `mix test`; run with:

      NOMBAONE_API_KEY=nbo_sandbox_… mix test --only integration

  Exercises a real lifecycle against a sandbox deployment (the deployed sandbox
  or a local isolated stack). No secrets are committed — the key comes from the
  environment.
  """

  use ExUnit.Case, async: false

  @moduletag :integration
  # The deployed sandbox can be network-flaky; give the client a little headroom.
  @moduletag timeout: 120_000

  alias Nombaone.{Customers, Plans, Sandbox, Subscriptions}

  setup_all do
    key =
      System.get_env("NOMBAONE_API_KEY") ||
        raise "set NOMBAONE_API_KEY (a nbo_sandbox_… key) to run the integration suite"

    opts = [max_retries: 3]
    opts = if url = System.get_env("NOMBAONE_BASE_URL"), do: [{:base_url, url} | opts], else: opts
    {:ok, client: Nombaone.new(key, opts)}
  end

  defp unique, do: System.unique_integer([:positive])

  test "the client is in sandbox mode", %{client: client} do
    assert client.mode == :sandbox
  end

  test "full lifecycle: customer → plan → price → sandbox card → active subscription → cancel", %{
    client: client
  } do
    assert {:ok, customer} =
             Customers.create(client, %{
               email: "elixir-it-#{unique()}@example.com",
               name: "Elixir IT"
             })

    assert customer.id =~ ~r/cus$/
    assert customer.mode == "sandbox"

    assert {:ok, plan} = Plans.create(client, %{name: "Elixir IT Plan #{unique()}"})

    assert {:ok, price} =
             Plans.Prices.create(client, plan.id, %{
               unit_amount_in_kobo: 250_000,
               interval: "month"
             })

    assert price.unit_amount_in_kobo == 250_000

    assert {:ok, method} =
             Sandbox.create_payment_method(client, %{
               customer_id: customer.id,
               behavior: "success"
             })

    assert {:ok, subscription} =
             Subscriptions.create(client, %{
               customer_id: customer.id,
               price_id: price.id,
               payment_method_id: method.id
             })

    assert subscription.status in ["active", "trialing"]

    # The test clock: force the next cycle through the real engine.
    assert {:ok, advance} = Sandbox.advance_cycle(client, subscription.id)
    assert %Nombaone.Invoice{} = advance.invoice

    # Upcoming-invoice preview + dunning read.
    assert {:ok, %Nombaone.UpcomingInvoice{}} =
             Subscriptions.retrieve_upcoming_invoice(client, subscription.id)

    assert {:ok, %Nombaone.DunningState{}} =
             Subscriptions.Dunning.retrieve(client, subscription.id)

    # Clean cancel.
    assert {:ok, canceled} = Subscriptions.cancel(client, subscription.id)
    assert canceled.status == "canceled"
  end

  test "idempotency replay returns the identical resource", %{client: client} do
    key = Nombaone.Util.uuid4()
    params = %{email: "elixir-idem-#{unique()}@example.com", name: "Idem"}

    assert {:ok, first} = Customers.create(client, params, idempotency_key: key)
    assert {:ok, second} = Customers.create(client, params, idempotency_key: key)
    assert first.id == second.id
  end

  test "a typed error carries code, and a request id", %{client: client} do
    assert {:error, %Nombaone.NotFoundError{} = error} =
             Customers.retrieve(client, "nbo000000000000cus")

    assert error.code == "CUSTOMER_NOT_FOUND"
    assert is_binary(error.request_id) and error.request_id != ""
    assert Exception.message(error) =~ error.hint or error.hint == ""
  end

  test "pagination threads real cursors", %{client: client} do
    # Ensure at least two customers exist.
    Customers.create!(client, %{email: "elixir-page-a-#{unique()}@example.com", name: "A"})
    Customers.create!(client, %{email: "elixir-page-b-#{unique()}@example.com", name: "B"})

    assert {:ok, page} = Customers.list(client, %{limit: 1})
    assert length(page.data) == 1

    if Nombaone.Page.has_next_page?(page) do
      assert {:ok, next} = Nombaone.Page.next_page(page)
      assert hd(next.data).id != hd(page.data).id
    end

    # Stream a handful across pages without touching cursors.
    ids = client |> stream_customers() |> Enum.take(3) |> Enum.map(& &1.id)
    assert length(ids) == length(Enum.uniq(ids))
  end

  defp stream_customers(client) do
    {:ok, page} = Customers.list(client, %{limit: 1})
    Nombaone.Page.stream(page)
  end
end
