defmodule Nombaone.Conformance.OpenAPICoverageTest do
  @moduledoc """
  Proves the SDK surface matches the committed OpenAPI spec in both directions:

    * every `METHOD /v1/path` the SDK emits corresponds to a spec operation
      (most-literal path match wins, so `/settlements/escrow` beats
      `/settlements/{id}`);
    * every spec operation (minus the documented exclusions) is exercised by at
      least one SDK method.
  """

  use ExUnit.Case, async: true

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

  alias Nombaone.Test.RecordingTransport

  @spec_path Path.join([__DIR__, "..", "..", "spec", "openapi.json"])

  # Deletable scaffold + infra endpoints, excluded from every SDK (§4).
  @excluded_prefixes ["/v1/health", "/v1/openapi", "/v1/examples"]

  # Every SDK method, invoked once with placeholder arguments. The recording
  # transport captures the route each produces.
  defp invocations(client) do
    [
      # customers (9)
      fn -> Customers.create(client, %{email: "a@b.co", name: "A"}) end,
      fn -> Customers.retrieve(client, "id") end,
      fn -> Customers.update(client, "id", %{name: "B"}) end,
      fn -> Customers.list(client, %{}) end,
      fn -> Customers.apply_discount(client, "id", %{coupon: "C"}) end,
      fn -> Customers.remove_discount(client, "id") end,
      fn -> Customers.grant_credit(client, "id", %{amount_in_kobo: 1}) end,
      fn -> Customers.retrieve_credit_balance(client, "id") end,
      fn -> Customers.void_credit(client, "id", "grant") end,
      # plans (5) + plans.prices (2)
      fn -> Plans.create(client, %{name: "P"}) end,
      fn -> Plans.retrieve(client, "id") end,
      fn -> Plans.update(client, "id", %{name: "Q"}) end,
      fn -> Plans.list(client, %{}) end,
      fn -> Plans.archive(client, "id") end,
      fn -> Plans.Prices.create(client, "id", %{unit_amount_in_kobo: 1, interval: "month"}) end,
      fn -> Plans.Prices.list(client, "id") end,
      # prices (3)
      fn -> Prices.retrieve(client, "id") end,
      fn -> Prices.list(client, %{}) end,
      fn -> Prices.deactivate(client, "id") end,
      # subscriptions (14)
      fn -> Subscriptions.create(client, %{customer_id: "c", price_id: "p"}) end,
      fn -> Subscriptions.retrieve(client, "id") end,
      fn -> Subscriptions.update(client, "id", %{metadata: %{}}) end,
      fn -> Subscriptions.list(client, %{}) end,
      fn -> Subscriptions.list_events(client, "id") end,
      fn -> Subscriptions.pause(client, "id") end,
      fn -> Subscriptions.resume(client, "id") end,
      fn -> Subscriptions.cancel(client, "id") end,
      fn -> Subscriptions.resubscribe(client, "id") end,
      fn -> Subscriptions.change(client, "id", %{price_id: "p"}) end,
      fn ->
        Subscriptions.update_payment_method(client, "id", %{payment_method_reference: "x"})
      end,
      fn -> Subscriptions.retrieve_upcoming_invoice(client, "id") end,
      fn -> Subscriptions.apply_discount(client, "id", %{coupon: "C"}) end,
      fn -> Subscriptions.remove_discount(client, "id") end,
      # subscriptions.schedule (3) + dunning (2)
      fn -> Subscriptions.Schedule.create(client, "id", %{price_id: "p"}) end,
      fn -> Subscriptions.Schedule.retrieve(client, "id") end,
      fn -> Subscriptions.Schedule.release(client, "id") end,
      fn -> Subscriptions.Dunning.retrieve(client, "id") end,
      fn -> Subscriptions.Dunning.list_attempts(client, "id") end,
      # invoices (3)
      fn -> Invoices.retrieve(client, "id") end,
      fn -> Invoices.list(client, %{}) end,
      fn -> Invoices.void(client, "id") end,
      # coupons (4)
      fn -> Coupons.create(client, %{code: "X", duration: "once"}) end,
      fn -> Coupons.retrieve(client, "id") end,
      fn -> Coupons.update(client, "id", %{max_redemptions: 1}) end,
      fn -> Coupons.list(client, %{}) end,
      # payment methods (6)
      fn ->
        PaymentMethods.setup(client, %{customer_ref: "c", amount_in_kobo: 1, callback_url: "u"})
      end,
      fn -> PaymentMethods.create_virtual_account(client, %{customer_ref: "c"}) end,
      fn -> PaymentMethods.retrieve(client, "id") end,
      fn -> PaymentMethods.list(client, %{}) end,
      fn -> PaymentMethods.set_default(client, "id") end,
      fn -> PaymentMethods.remove(client, "id") end,
      # mandates (2)
      fn -> Mandates.create(client, %{customer_ref: "c", max_amount_in_kobo: 1}) end,
      fn -> Mandates.retrieve(client, "id") end,
      # settlements (5)
      fn -> Settlements.retrieve(client, "id") end,
      fn -> Settlements.list(client, %{}) end,
      fn -> Settlements.retrieve_escrow(client) end,
      fn -> Settlements.refund(client, "id") end,
      fn ->
        Settlements.create_payout(client, %{
          amount_in_kobo: 1,
          bank_code: "058",
          account_number: "0"
        })
      end,
      # webhook endpoints (6) + deliveries (3)
      fn -> WebhookEndpoints.create(client, %{url: "u"}) end,
      fn -> WebhookEndpoints.retrieve(client, "id") end,
      fn -> WebhookEndpoints.update(client, "id", %{url: "u"}) end,
      fn -> WebhookEndpoints.list(client, %{}) end,
      fn -> WebhookEndpoints.delete(client, "id") end,
      fn -> WebhookEndpoints.rotate_secret(client, "id") end,
      fn -> WebhookEndpoints.Deliveries.list(client, "id") end,
      fn -> WebhookEndpoints.Deliveries.retrieve(client, "id", "del") end,
      fn -> WebhookEndpoints.Deliveries.replay(client, "id", "del") end,
      # events (3)
      fn -> Events.list(client, %{}) end,
      fn -> Events.retrieve(client, "id") end,
      fn -> Events.catalog(client) end,
      # organization (2) + billing (2)
      fn -> Organization.retrieve(client) end,
      fn -> Organization.update(client, %{settlement_mode: "split_at_collection"}) end,
      fn -> Organization.Billing.retrieve(client) end,
      fn -> Organization.Billing.update(client, %{comms_enabled: true}) end,
      # metrics (1)
      fn -> Metrics.billing(client, %{}) end,
      # sandbox (3)
      fn -> Sandbox.create_payment_method(client, %{customer_id: "c"}) end,
      fn -> Sandbox.advance_cycle(client, "id") end,
      fn -> Sandbox.simulate_webhook(client, %{type: "invoice.paid"}) end
    ]
  end

  setup_all do
    spec = @spec_path |> File.read!() |> Jason.decode!()

    spec_ops =
      for {path, methods} <- spec["paths"],
          {method, _op} <- methods,
          method in ~w(get post put patch delete),
          do: {method, path}

    pid = RecordingTransport.new()

    client =
      Nombaone.new("nbo_sandbox_conformance",
        transport: RecordingTransport,
        transport_options: pid
      )

    Enum.each(invocations(client), fn thunk -> thunk.() end)

    emitted =
      for request <- RecordingTransport.requests(pid) do
        {Atom.to_string(request.method), URI.parse(request.url).path}
      end

    {:ok, spec_ops: spec_ops, emitted: emitted}
  end

  test "the invocation list covers all 78 SDK methods", %{emitted: emitted} do
    assert length(emitted) == 78
  end

  test "no SDK call is outside the spec", %{spec_ops: spec_ops, emitted: emitted} do
    orphans =
      emitted
      |> Enum.reject(fn {method, path} -> best_match(spec_ops, method, path) != nil end)
      |> Enum.uniq()

    assert orphans == [], "SDK routes not found in the spec: #{inspect(orphans)}"
  end

  test "every spec operation (minus exclusions) is exercised by an SDK method", %{
    spec_ops: spec_ops,
    emitted: emitted
  } do
    covered =
      emitted
      |> Enum.map(fn {method, path} -> best_match(spec_ops, method, path) end)
      |> Enum.reject(&is_nil/1)
      |> MapSet.new()

    uncovered =
      spec_ops
      |> Enum.reject(fn op -> excluded?(op) or MapSet.member?(covered, op) end)
      |> Enum.sort()

    assert uncovered == [], "Spec operations with no SDK coverage: #{inspect(uncovered)}"
  end

  # The most-literal matching spec op for an emitted route, or nil.
  defp best_match(spec_ops, method, path) do
    emitted_segs = segments(path)

    spec_ops
    |> Enum.filter(fn {spec_method, spec_path} ->
      spec_method == method and path_matches?(segments(spec_path), emitted_segs)
    end)
    |> Enum.max_by(fn {_m, spec_path} -> literal_count(segments(spec_path)) end, fn -> nil end)
  end

  defp path_matches?(spec_segs, emitted_segs) do
    length(spec_segs) == length(emitted_segs) and
      spec_segs
      |> Enum.zip(emitted_segs)
      |> Enum.all?(fn {spec_seg, emitted_seg} -> param?(spec_seg) or spec_seg == emitted_seg end)
  end

  defp segments(path), do: path |> String.trim_leading("/") |> String.split("/")
  defp param?(segment), do: String.starts_with?(segment, "{") and String.ends_with?(segment, "}")
  defp literal_count(segments), do: Enum.count(segments, &(not param?(&1)))

  defp excluded?({_method, path}),
    do: Enum.any?(@excluded_prefixes, &String.starts_with?(path, &1))
end
