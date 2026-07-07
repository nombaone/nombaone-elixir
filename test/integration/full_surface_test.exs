defmodule Nombaone.Integration.FullSurfaceTest do
  @moduledoc """
  Exhaustive live walk: invokes **every** SDK method against a sandbox
  deployment and asserts none crash or mis-cast. Each call is classified as:

    * `ok`          — a 2xx parsed into the expected struct/page/map;
    * `typed_error` — a `Nombaone.*Error` (the SDK built the request and parsed
      the error response — a correct outcome for dummy ids / unavailable infra);
    * `BUG`         — a crash, a non-exception error, or an `{:ok, _}` of the
      wrong shape. **Must be zero.**

  Run:  NOMBAONE_API_KEY=nbo_sandbox_… mix test --only integration
  """

  use ExUnit.Case, async: false

  @moduletag :integration
  @moduletag timeout: 300_000

  alias Nombaone.{
    Coupons,
    Customers,
    Events,
    Invoices,
    Mandates,
    Metrics,
    Organization,
    PaymentMethods,
    Plans,
    Prices,
    Sandbox,
    Settlements,
    Subscriptions,
    WebhookEndpoints
  }

  setup_all do
    key =
      System.get_env("NOMBAONE_API_KEY") ||
        raise "set NOMBAONE_API_KEY (a nbo_sandbox_… key) to run the integration suite"

    opts = [max_retries: 3]
    opts = if url = System.get_env("NOMBAONE_BASE_URL"), do: [{:base_url, url} | opts], else: opts
    {:ok, client: Nombaone.new(key, opts)}
  end

  test "every one of the 78 methods round-trips against the sandbox with no parse-bugs", %{
    client: client
  } do
    ctx = build_prerequisites(client)

    results = walk(client, ctx)

    report(results)

    bugs = Enum.filter(results, fn {_label, status, _detail} -> status == :bug end)
    oks = Enum.count(results, fn {_l, s, _d} -> s == :ok end)

    assert length(results) == 78, "expected 78 method calls, walked #{length(results)}"
    assert bugs == [], "parse-bugs found:\n" <> Enum.map_join(bugs, "\n", &format_row/1)
    # Sanity: with real prerequisites, the large majority must be genuine 2xx.
    assert oks >= 55, "only #{oks}/78 returned a 2xx struct — investigate the typed errors above"
  end

  # --- prerequisites: real resources so most methods get a genuine 2xx ---

  defp build_prerequisites(client) do
    n = System.unique_integer([:positive])

    customer = Customers.create!(client, %{email: "surface-#{n}@example.com", name: "Surface"})
    plan = Plans.create!(client, %{name: "Surface Plan #{n}"})

    price_a =
      Plans.Prices.create!(client, plan.id, %{unit_amount_in_kobo: 250_000, interval: "month"})

    price_b =
      Plans.Prices.create!(client, plan.id, %{unit_amount_in_kobo: 400_000, interval: "month"})

    method =
      Sandbox.create_payment_method!(client, %{customer_id: customer.id, behavior: "success"})

    method2 =
      Sandbox.create_payment_method!(client, %{customer_id: customer.id, behavior: "success"})

    sub_a = subscribe!(client, customer, price_a, method)
    sub_pause = subscribe!(client, customer, price_a, method)
    sub_cancel = subscribe!(client, customer, price_a, method)

    coupon_customer =
      Coupons.create!(client, %{code: "SURFC#{n}", percent_off: 10, duration: "once"})

    coupon_sub = Coupons.create!(client, %{code: "SURFS#{n}", percent_off: 15, duration: "once"})

    endpoint = WebhookEndpoints.create!(client, %{url: "https://example.com/hooks/#{n}"})
    endpoint_del = WebhookEndpoints.create!(client, %{url: "https://example.com/hooks/del-#{n}"})

    grant =
      Customers.grant_credit!(client, customer.id, %{amount_in_kobo: 100_000, source: "goodwill"})

    plan_archive = Plans.create!(client, %{name: "Surface Archive #{n}"})

    price_deactivate =
      Plans.Prices.create!(client, plan.id, %{unit_amount_in_kobo: 100, interval: "month"})

    method_remove =
      Sandbox.create_payment_method!(client, %{customer_id: customer.id, behavior: "success"})

    advance = Sandbox.advance_cycle!(client, sub_a.id)
    event_id = first_event_id(client)

    %{
      n: n,
      customer: customer,
      plan: plan,
      price_a: price_a,
      price_b: price_b,
      method2: method2,
      sub_a: sub_a,
      sub_pause: sub_pause,
      sub_cancel: sub_cancel,
      coupon_customer: coupon_customer,
      coupon_sub: coupon_sub,
      endpoint: endpoint,
      endpoint_del: endpoint_del,
      grant: grant,
      plan_archive: plan_archive,
      price_deactivate: price_deactivate,
      method_remove: method_remove,
      invoice: advance.invoice,
      event_id: event_id
    }
  end

  defp subscribe!(client, customer, price, method) do
    Subscriptions.create!(client, %{
      customer_id: customer.id,
      price_id: price.id,
      payment_method_id: method.id
    })
  end

  defp first_event_id(client) do
    case Events.list(client, %{limit: 1}) do
      {:ok, %{data: [event | _]}} -> event.id
      _ -> "nbo000000000000evt"
    end
  end

  # --- the walk: every method, in a dependency-safe order ---

  defp walk(client, c) do
    cust = c.customer.id
    sub_a = c.sub_a.id

    [
      # customers (9)
      run("customers.create", Nombaone.Customer, fn ->
        Customers.create(client, %{
          email: "w-#{c.n}-#{System.unique_integer([:positive])}@example.com",
          name: "W"
        })
      end),
      run("customers.retrieve", Nombaone.Customer, fn -> Customers.retrieve(client, cust) end),
      run("customers.update", Nombaone.Customer, fn ->
        Customers.update(client, cust, %{metadata: %{walked: true}})
      end),
      run("customers.list", :page, fn -> Customers.list(client, %{limit: 2}) end),
      run("customers.apply_discount", Nombaone.Discount, fn ->
        Customers.apply_discount(client, cust, %{coupon: c.coupon_customer.code})
      end),
      run("customers.remove_discount", Nombaone.Discount, fn ->
        Customers.remove_discount(client, cust)
      end),
      run("customers.grant_credit", Nombaone.CreditGrant, fn ->
        Customers.grant_credit(client, cust, %{amount_in_kobo: 50_000, source: "goodwill"})
      end),
      run("customers.retrieve_credit_balance", Nombaone.CreditBalance, fn ->
        Customers.retrieve_credit_balance(client, cust)
      end),
      run("customers.void_credit", Nombaone.CreditGrant, fn ->
        Customers.void_credit(client, cust, c.grant.id)
      end),

      # plans (5) + plans.prices (2)
      run("plans.create", Nombaone.Plan, fn ->
        Plans.create(client, %{name: "W Plan #{System.unique_integer([:positive])}"})
      end),
      run("plans.retrieve", Nombaone.Plan, fn -> Plans.retrieve(client, c.plan.id) end),
      run("plans.update", Nombaone.Plan, fn ->
        Plans.update(client, c.plan.id, %{description: "walked"})
      end),
      run("plans.list", :page, fn -> Plans.list(client, %{limit: 2}) end),
      run("plans.archive", Nombaone.Plan, fn -> Plans.archive(client, c.plan_archive.id) end),
      run("plans.prices.create", Nombaone.Price, fn ->
        Plans.Prices.create(client, c.plan.id, %{unit_amount_in_kobo: 300_000, interval: "year"})
      end),
      run("plans.prices.list", :page, fn -> Plans.Prices.list(client, c.plan.id) end),

      # prices (3)
      run("prices.retrieve", Nombaone.Price, fn -> Prices.retrieve(client, c.price_a.id) end),
      run("prices.list", :page, fn -> Prices.list(client, %{plan_ref: c.plan.id}) end),
      run("prices.deactivate", Nombaone.Price, fn ->
        Prices.deactivate(client, c.price_deactivate.id)
      end),

      # subscriptions reads + non-terminal mutations on sub_a (14)
      run("subscriptions.create", Nombaone.Subscription, fn ->
        subscribe(client, c.customer, c.price_a, c.method2)
      end),
      run("subscriptions.retrieve", Nombaone.Subscription, fn ->
        Subscriptions.retrieve(client, sub_a)
      end),
      run("subscriptions.update", Nombaone.Subscription, fn ->
        Subscriptions.update(client, sub_a, %{metadata: %{walked: true}})
      end),
      run("subscriptions.list", :page, fn -> Subscriptions.list(client, %{customer_id: cust}) end),
      run("subscriptions.list_events", :page, fn -> Subscriptions.list_events(client, sub_a) end),
      run("subscriptions.retrieve_upcoming_invoice", Nombaone.UpcomingInvoice, fn ->
        Subscriptions.retrieve_upcoming_invoice(client, sub_a)
      end),
      run("subscriptions.apply_discount", Nombaone.Discount, fn ->
        Subscriptions.apply_discount(client, sub_a, %{coupon: c.coupon_sub.code})
      end),
      run("subscriptions.remove_discount", Nombaone.Discount, fn ->
        Subscriptions.remove_discount(client, sub_a)
      end),
      run("subscriptions.update_payment_method", Nombaone.PaymentMethod, fn ->
        Subscriptions.update_payment_method(client, sub_a, %{
          payment_method_reference: c.method2.id
        })
      end),
      run("subscriptions.pause", Nombaone.Subscription, fn ->
        Subscriptions.pause(client, c.sub_pause.id)
      end),
      run("subscriptions.resume", Nombaone.Subscription, fn ->
        Subscriptions.resume(client, c.sub_pause.id)
      end),
      run("subscriptions.change", Nombaone.Subscription, fn ->
        Subscriptions.change(client, sub_a, %{price_id: c.price_b.id})
      end),
      run("subscriptions.cancel", Nombaone.Subscription, fn ->
        Subscriptions.cancel(client, c.sub_cancel.id)
      end),
      run("subscriptions.resubscribe", Nombaone.Subscription, fn ->
        Subscriptions.resubscribe(client, c.sub_cancel.id)
      end),

      # subscriptions.schedule (3) + dunning (2)
      run("subscriptions.schedule.create", Nombaone.SubscriptionSchedule, fn ->
        Subscriptions.Schedule.create(client, sub_a, %{price_id: c.price_b.id})
      end),
      run("subscriptions.schedule.retrieve", Nombaone.SubscriptionSchedule, fn ->
        Subscriptions.Schedule.retrieve(client, sub_a)
      end),
      run("subscriptions.schedule.release", Nombaone.SubscriptionSchedule, fn ->
        Subscriptions.Schedule.release(client, sub_a)
      end),
      run("subscriptions.dunning.retrieve", Nombaone.DunningState, fn ->
        Subscriptions.Dunning.retrieve(client, sub_a)
      end),
      run("subscriptions.dunning.list_attempts", :page, fn ->
        Subscriptions.Dunning.list_attempts(client, sub_a)
      end),

      # invoices (3)
      run("invoices.retrieve", Nombaone.Invoice, fn -> Invoices.retrieve(client, c.invoice.id) end),
      run("invoices.list", :page, fn -> Invoices.list(client, %{customer_id: cust}) end),
      run("invoices.void", Nombaone.Invoice, fn -> Invoices.void(client, c.invoice.id) end),

      # coupons (4)
      run("coupons.create", Nombaone.Coupon, fn ->
        Coupons.create(client, %{
          code: "WLK#{System.unique_integer([:positive])}",
          amount_off_in_kobo: 5_000,
          duration: "once"
        })
      end),
      run("coupons.retrieve", Nombaone.Coupon, fn ->
        Coupons.retrieve(client, c.coupon_customer.id)
      end),
      run("coupons.update", Nombaone.Coupon, fn ->
        Coupons.update(client, c.coupon_customer.id, %{max_redemptions: 100})
      end),
      run("coupons.list", :page, fn -> Coupons.list(client, %{limit: 2}) end),

      # payment methods (6)
      run("payment_methods.setup", Nombaone.CheckoutSetup, fn ->
        PaymentMethods.setup(client, %{
          customer_ref: cust,
          amount_in_kobo: 5_000,
          callback_url: "https://example.com/return"
        })
      end),
      run("payment_methods.create_virtual_account", Nombaone.VirtualAccount, fn ->
        PaymentMethods.create_virtual_account(client, %{customer_ref: cust})
      end),
      run("payment_methods.retrieve", Nombaone.PaymentMethod, fn ->
        PaymentMethods.retrieve(client, c.method_remove.id)
      end),
      run("payment_methods.list", :page, fn ->
        PaymentMethods.list(client, %{customer_ref: cust})
      end),
      run("payment_methods.set_default", Nombaone.PaymentMethod, fn ->
        PaymentMethods.set_default(client, c.method_remove.id)
      end),
      run("payment_methods.remove", Nombaone.PaymentMethod, fn ->
        PaymentMethods.remove(client, c.method_remove.id)
      end),

      # mandates (2) — NIBSS upstream is often down in sandbox → typed error is correct
      run("mandates.create", Nombaone.MandateSetup, fn ->
        Mandates.create(client, mandate_params(cust))
      end),
      run("mandates.retrieve", Nombaone.PaymentMethod, fn ->
        Mandates.retrieve(client, "nbo000000000000pmt")
      end),

      # settlements (5) — sandbox org may have no subaccount → typed error is correct
      run("settlements.retrieve", Nombaone.Settlement, fn ->
        Settlements.retrieve(client, "nbo000000000000stl")
      end),
      run("settlements.list", :page, fn -> Settlements.list(client, %{limit: 2}) end),
      run("settlements.retrieve_escrow", Nombaone.Escrow, fn ->
        Settlements.retrieve_escrow(client)
      end),
      run("settlements.refund", Nombaone.Refund, fn ->
        Settlements.refund(client, "nbo000000000000stl")
      end),
      run("settlements.create_payout", Nombaone.Payout, fn ->
        Settlements.create_payout(
          client,
          %{amount_in_kobo: 1_000, bank_code: "058", account_number: "0123456789"},
          idempotency_key: "walk-payout-#{c.n}"
        )
      end),

      # webhook endpoints (6) + deliveries (3)
      run("webhook_endpoints.create", Nombaone.WebhookEndpointWithSecret, fn ->
        WebhookEndpoints.create(client, %{
          url: "https://example.com/hooks/w-#{System.unique_integer([:positive])}"
        })
      end),
      run("webhook_endpoints.retrieve", Nombaone.WebhookEndpoint, fn ->
        WebhookEndpoints.retrieve(client, c.endpoint.id)
      end),
      run("webhook_endpoints.update", Nombaone.WebhookEndpoint, fn ->
        WebhookEndpoints.update(client, c.endpoint.id, %{enabled_events: ["invoice.paid"]})
      end),
      run("webhook_endpoints.list", :page, fn -> WebhookEndpoints.list(client, %{limit: 2}) end),
      run("webhook_endpoints.rotate_secret", Nombaone.RotatedWebhookSecret, fn ->
        WebhookEndpoints.rotate_secret(client, c.endpoint.id)
      end),
      run("webhook_endpoints.delete", Nombaone.WebhookEndpoint, fn ->
        WebhookEndpoints.delete(client, c.endpoint_del.id)
      end),
      run("webhook_endpoints.deliveries.list", :page, fn ->
        WebhookEndpoints.Deliveries.list(client, c.endpoint.id)
      end),
      run("webhook_endpoints.deliveries.retrieve", Nombaone.WebhookDelivery, fn ->
        WebhookEndpoints.Deliveries.retrieve(client, c.endpoint.id, "nbo000000000000whd")
      end),
      run("webhook_endpoints.deliveries.replay", Nombaone.WebhookDelivery, fn ->
        WebhookEndpoints.Deliveries.replay(client, c.endpoint.id, "nbo000000000000whd")
      end),

      # events (3)
      run("events.list", :page, fn -> Events.list(client, %{limit: 2}) end),
      run("events.retrieve", Nombaone.DomainEvent, fn -> Events.retrieve(client, c.event_id) end),
      run("events.catalog", :map, fn -> Events.catalog(client) end),

      # organization (2) + billing (2)
      run("organization.retrieve", Nombaone.TenantSettings, fn ->
        Organization.retrieve(client)
      end),
      run("organization.update", Nombaone.TenantSettings, fn ->
        Organization.update(client, %{branding: %{display_name: "Surface #{c.n}"}})
      end),
      run("organization.billing.retrieve", Nombaone.BillingSettings, fn ->
        Organization.Billing.retrieve(client)
      end),
      run("organization.billing.update", Nombaone.BillingSettings, fn ->
        Organization.Billing.update(client, %{comms_enabled: true})
      end),

      # metrics (1)
      run("metrics.billing", Nombaone.BillingMetrics, fn -> Metrics.billing(client, %{}) end),

      # sandbox (3)
      run("sandbox.create_payment_method", Nombaone.PaymentMethod, fn ->
        Sandbox.create_payment_method(client, %{customer_id: cust, behavior: "requires_otp"})
      end),
      run("sandbox.advance_cycle", Nombaone.AdvanceCycleResult, fn ->
        Sandbox.advance_cycle(client, sub_a)
      end),
      run("sandbox.simulate_webhook", Nombaone.WebhookSimulation, fn ->
        Sandbox.simulate_webhook(client, %{
          type: "invoice.paid",
          payload: %{reference: c.invoice.id}
        })
      end)
    ]
  end

  defp subscribe(client, customer, price, method) do
    Subscriptions.create(client, %{
      customer_id: customer.id,
      price_id: price.id,
      payment_method_id: method.id
    })
  end

  defp mandate_params(customer_ref) do
    %{
      customer_ref: customer_ref,
      customer_account_number: "0123456789",
      bank_code: "058",
      customer_name: "Surface Demo",
      customer_account_name: "Surface Demo",
      customer_phone_number: "+2348012345678",
      customer_address: "1 Marina, Lagos",
      narration: "Surface walk",
      max_amount_in_kobo: 500_000
    }
  end

  # --- classifier ---

  defp run(label, expected, fun) do
    outcome =
      try do
        fun.()
      rescue
        error -> {:raised, Exception.message(error)}
      catch
        kind, value -> {:raised, "#{kind}: #{inspect(value)}"}
      end

    classify(label, expected, outcome)
  end

  defp classify(label, expected, outcome) do
    {status, detail} = classify_outcome(outcome, expected)
    {label, status, detail}
  end

  defp classify_outcome({:ok, value}, expected), do: classify_ok(value, expected)

  defp classify_outcome({:error, %{__exception__: true} = error}, _expected),
    do: {:typed_error, error_code(error)}

  defp classify_outcome({:error, other}, _expected),
    do: {:bug, "non-exception error term: #{inspect(other)}"}

  defp classify_outcome({:raised, message}, _expected), do: {:bug, "RAISED: #{message}"}

  defp classify_ok(%module{}, module), do: {:ok, inspect(module)}
  defp classify_ok(%Nombaone.Page{data: data}, :page), do: {:ok, "page(#{length(data)})"}

  defp classify_ok(map, :map) when is_map(map) and not is_struct(map),
    do: {:ok, "map(#{map_size(map)})"}

  defp classify_ok(%wrong{}, expected),
    do: {:bug, "expected #{inspect(expected)}, got %#{inspect(wrong)}{}"}

  defp classify_ok(other, expected),
    do: {:bug, "expected #{inspect(expected)}, got #{inspect(other)}"}

  defp error_code(%module{} = error) do
    case Map.get(error, :code) do
      nil -> inspect(module)
      code -> "#{code} (#{module |> Module.split() |> List.last()})"
    end
  end

  # --- reporting ---

  defp report(results) do
    counts = Enum.frequencies_by(results, fn {_l, status, _d} -> status end)

    IO.puts("\n===== full-surface walk against the live sandbox =====")
    Enum.each(results, &IO.puts(format_row(&1)))

    # A one-line verdict the product owner can read and trust at a glance.
    IO.puts(
      "\n#{length(results)} methods | ok #{Map.get(counts, :ok, 0)} | " <>
        "expected-errors #{Map.get(counts, :typed_error, 0)} | DEFECTS #{Map.get(counts, :bug, 0)}\n"
    )
  end

  defp format_row({label, :ok, detail}), do: "  OK          #{pad(label)} → #{detail}"
  defp format_row({label, :typed_error, code}), do: "  typed-error #{pad(label)} → #{code}"
  defp format_row({label, :bug, reason}), do: "  BUG ✗       #{pad(label)} → #{reason}"

  defp pad(label), do: String.pad_trailing(label, 44)
end
