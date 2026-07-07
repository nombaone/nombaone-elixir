defmodule Nombaone.MoneyPlatformTest do
  use Nombaone.Test.WireCase, async: true

  alias Nombaone.{
    Events,
    Mandates,
    Metrics,
    Organization,
    PaymentMethods,
    Sandbox,
    Settlements,
    WebhookEndpoints
  }

  @payment_method %{
    "domain" => "payment_method",
    "id" => "nbo123456789012pmt",
    "customerId" => "nbo123456789012cus",
    "kind" => "card",
    "status" => "active",
    "isDefault" => true,
    "brand" => "visa",
    "last4" => "4242",
    "expMonth" => 12,
    "expYear" => 2030,
    "mode" => "sandbox",
    "createdAt" => "x",
    "updatedAt" => "y"
  }

  describe "PaymentMethods" do
    test "setup POSTs /payment-methods/setup and returns a CheckoutSetup" do
      setup = %{
        "domain" => "checkout_setup",
        "reference" => "ref",
        "checkoutLink" => "https://checkout"
      }

      {client, pid} = mock(MockTransport.json(201, MockTransport.envelope(setup, status: 201)))

      assert {:ok, %Nombaone.CheckoutSetup{checkout_link: "https://checkout"}} =
               PaymentMethods.setup(client, %{
                 customer_ref: "cus_1",
                 amount_in_kobo: 5_000,
                 callback_url: "https://x"
               })

      assert request(pid).url =~ "/v1/payment-methods/setup"

      assert body(request(pid)) == %{
               "customerRef" => "cus_1",
               "amountInKobo" => 5_000,
               "callbackUrl" => "https://x"
             }
    end

    test "create_virtual_account POSTs /payment-methods/virtual-account" do
      va = %{
        "domain" => "virtual_account",
        "reference" => "r",
        "bankName" => "GTB",
        "accountNumber" => "0123",
        "accountName" => "Ada",
        "accountRef" => "ar"
      }

      {client, pid} = mock(MockTransport.json(201, MockTransport.envelope(va, status: 201)))

      assert {:ok, %Nombaone.VirtualAccount{account_number: "0123"}} =
               PaymentMethods.create_virtual_account(client, %{customer_ref: "cus_1"})

      assert request(pid).url =~ "/v1/payment-methods/virtual-account"
    end

    test "retrieve/list/set_default/remove hit the right routes" do
      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@payment_method)))
      assert {:ok, %Nombaone.PaymentMethod{}} = PaymentMethods.retrieve(client, "pmt_1")
      assert request(pid).url =~ "/v1/payment-methods/pmt_1"

      {client, pid} =
        mock(
          MockTransport.json(200, MockTransport.envelope([@payment_method], pagination: page()))
        )

      assert {:ok, %Nombaone.Page{}} = PaymentMethods.list(client, %{customer_ref: "cus_1"})
      assert request(pid).url =~ "customerRef=cus_1"

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@payment_method)))
      assert {:ok, _} = PaymentMethods.set_default(client, "pmt_1")
      assert request(pid).method == :post
      assert request(pid).url =~ "/v1/payment-methods/pmt_1/default"

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@payment_method)))
      assert {:ok, _} = PaymentMethods.remove(client, "pmt_1")
      assert request(pid).method == :delete
    end
  end

  describe "Mandates" do
    test "create POSTs /mandates and returns a MandateSetup" do
      setup = %{
        "domain" => "mandate_setup",
        "reference" => "pmt_x",
        "mandateRef" => "m",
        "status" => "consent_pending",
        "consentInstruction" => "Approve in your bank app"
      }

      {client, pid} = mock(MockTransport.json(201, MockTransport.envelope(setup, status: 201)))

      assert {:ok, %Nombaone.MandateSetup{status: "consent_pending"}} =
               Mandates.create(client, %{customer_ref: "cus_1", max_amount_in_kobo: 500_000})

      assert request(pid).url =~ "/v1/mandates"
      assert header(request(pid), "idempotency-key") != nil
    end

    test "retrieve returns a PaymentMethod (not a mandate object)" do
      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@payment_method)))
      assert {:ok, %Nombaone.PaymentMethod{}} = Mandates.retrieve(client, "mandate_1")
      assert request(pid).url =~ "/v1/mandates/mandate_1"
    end
  end

  describe "Settlements" do
    @settlement %{
      "domain" => "settlement",
      "id" => "nbo1stl",
      "invoiceReference" => "inv",
      "subAccountRef" => "sa",
      "splitReference" => nil,
      "merchantTxRef" => "mtx",
      "grossInKobo" => 250_000,
      "platformFeeInKobo" => 5_000,
      "netToTenantInKobo" => 245_000,
      "status" => "settled",
      "createdAt" => "x"
    }

    test "retrieve and list" do
      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@settlement)))

      assert {:ok, %Nombaone.Settlement{net_to_tenant_in_kobo: 245_000}} =
               Settlements.retrieve(client, "stl_1")

      assert request(pid).url =~ "/v1/settlements/stl_1"

      {client, pid} =
        mock(MockTransport.json(200, MockTransport.envelope([@settlement], pagination: page())))

      assert {:ok, %Nombaone.Page{}} = Settlements.list(client, %{status: "settled"})
      assert request(pid).url =~ "status=settled"
    end

    test "retrieve_escrow GETs /settlements/escrow" do
      escrow = %{
        "domain" => "escrow",
        "lockedInKobo" => 0,
        "since" => "x",
        "balanceInKobo" => 245_000,
        "minWithdrawableInKobo" => 10_000,
        "availableInKobo" => 245_000
      }

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(escrow)))

      assert {:ok, %Nombaone.Escrow{available_in_kobo: 245_000}} =
               Settlements.retrieve_escrow(client)

      assert request(pid).url =~ "/v1/settlements/escrow"
    end

    test "refund POSTs /settlements/{id}/refund" do
      refund = %{
        "domain" => "refund",
        "id" => "nbo1ref",
        "settlementReference" => "stl",
        "subAccountRef" => "sa",
        "amountInKobo" => 100_000,
        "status" => "pending",
        "providerReference" => nil,
        "createdAt" => "x"
      }

      {client, pid} = mock(MockTransport.json(201, MockTransport.envelope(refund, status: 201)))

      assert {:ok, %Nombaone.Refund{amount_in_kobo: 100_000}} =
               Settlements.refund(client, "stl_1", %{amount_in_kobo: 100_000})

      assert request(pid).url =~ "/v1/settlements/stl_1/refund"
      assert header(request(pid), "idempotency-key") != nil
    end

    test "create_payout POSTs /settlements/payout" do
      payout = %{
        "domain" => "payout",
        "id" => "nbo1pay",
        "subAccountRef" => "sa",
        "amountInKobo" => 5_000_000,
        "bankCode" => "058",
        "accountNumber" => "0123456789",
        "resolvedAccountName" => nil,
        "status" => "pending",
        "providerReference" => nil,
        "failureReason" => nil,
        "createdAt" => "x"
      }

      {client, pid} = mock(MockTransport.json(201, MockTransport.envelope(payout, status: 201)))

      assert {:ok, %Nombaone.Payout{amount_in_kobo: 5_000_000}} =
               Settlements.create_payout(
                 client,
                 %{amount_in_kobo: 5_000_000, bank_code: "058", account_number: "0123456789"},
                 idempotency_key: "payout-1"
               )

      assert request(pid).url =~ "/v1/settlements/payout"
      assert header(request(pid), "idempotency-key") == "payout-1"
    end
  end

  describe "WebhookEndpoints" do
    @endpoint %{
      "domain" => "webhook",
      "id" => "nbo1whk",
      "url" => "https://x",
      "enabledEvents" => ["*"],
      "signingSecretPrefix" => "nbo_whsec_ab",
      "disabledAt" => nil,
      "createdAt" => "x"
    }

    test "create returns the full signing secret exactly once" do
      with_secret = Map.put(@endpoint, "signingSecret", "nbo_whsec_full_secret")

      {client, pid} =
        mock(MockTransport.json(201, MockTransport.envelope(with_secret, status: 201)))

      assert {:ok, %Nombaone.WebhookEndpointWithSecret{signing_secret: "nbo_whsec_full_secret"}} =
               WebhookEndpoints.create(client, %{
                 url: "https://x",
                 enabled_events: ["invoice.paid"]
               })

      assert request(pid).url =~ "/v1/webhooks"
      assert body(request(pid)) == %{"url" => "https://x", "enabledEvents" => ["invoice.paid"]}
    end

    test "retrieve/update/list/delete/rotate_secret map correctly" do
      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@endpoint)))
      assert {:ok, %Nombaone.WebhookEndpoint{}} = WebhookEndpoints.retrieve(client, "whk_1")
      assert request(pid).method == :get

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@endpoint)))
      assert {:ok, _} = WebhookEndpoints.update(client, "whk_1", %{disabled: true})
      assert request(pid).method == :patch
      assert body(request(pid)) == %{"disabled" => true}

      {client, pid} =
        mock(MockTransport.json(200, MockTransport.envelope([@endpoint], pagination: page())))

      assert {:ok, %Nombaone.Page{}} = WebhookEndpoints.list(client)
      assert request(pid).url =~ "/v1/webhooks"

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@endpoint)))
      assert {:ok, _} = WebhookEndpoints.delete(client, "whk_1")
      assert request(pid).method == :delete

      rotated = %{
        "domain" => "webhook_secret",
        "id" => "nbo1whk",
        "signingSecret" => "nbo_whsec_new",
        "signingSecretPrefix" => "nbo_whsec_ne"
      }

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(rotated)))

      assert {:ok, %Nombaone.RotatedWebhookSecret{signing_secret: "nbo_whsec_new"}} =
               WebhookEndpoints.rotate_secret(client, "whk_1")

      assert request(pid).url =~ "/v1/webhooks/whk_1/rotate-secret"
    end
  end

  describe "WebhookEndpoints.Deliveries" do
    @delivery %{
      "domain" => "webhook_delivery",
      "id" => "nbo1whd",
      "eventType" => "invoice.paid",
      "endpointId" => "whk_1",
      "eventId" => "nbo1evt",
      "status" => "succeeded",
      "attempts" => 1,
      "nextAttemptAt" => nil,
      "lastAttemptAt" => "x",
      "responseStatus" => 200,
      "replayedAt" => nil,
      "replayCount" => 0,
      "createdAt" => "x"
    }

    test "list/retrieve/replay under an endpoint" do
      {client, pid} =
        mock(MockTransport.json(200, MockTransport.envelope([@delivery], pagination: page())))

      assert {:ok, %Nombaone.Page{data: [%Nombaone.WebhookDelivery{}]}} =
               WebhookEndpoints.Deliveries.list(client, "whk_1", %{status: "dead"})

      assert request(pid).url =~ "/v1/webhooks/whk_1/deliveries"
      assert request(pid).url =~ "status=dead"

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@delivery)))
      assert {:ok, _} = WebhookEndpoints.Deliveries.retrieve(client, "whk_1", "whd_1")
      assert request(pid).url =~ "/v1/webhooks/whk_1/deliveries/whd_1"

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@delivery)))
      assert {:ok, _} = WebhookEndpoints.Deliveries.replay(client, "whk_1", "whd_1")
      assert request(pid).method == :post
      assert request(pid).url =~ "/v1/webhooks/whk_1/deliveries/whd_1/replay"
    end
  end

  describe "Events" do
    @event %{
      "domain" => "event",
      "id" => "nbo1evt",
      "type" => "invoice.paid",
      "payload" => %{"reference" => "inv"},
      "createdAt" => "x"
    }

    test "list and retrieve" do
      {client, pid} =
        mock(MockTransport.json(200, MockTransport.envelope([@event], pagination: page())))

      assert {:ok, %Nombaone.Page{data: [%Nombaone.DomainEvent{}]}} =
               Events.list(client, %{type: "invoice.paid"})

      assert request(pid).url =~ "type=invoice.paid"

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@event)))

      assert {:ok, %Nombaone.DomainEvent{payload: %{"reference" => "inv"}}} =
               Events.retrieve(client, "evt_1")

      assert request(pid).url =~ "/v1/events/evt_1"
    end

    test "catalog returns a map of type => EventCatalogEntry, keys kept verbatim" do
      catalog = %{"invoice.paid" => %{"when" => "An invoice is paid", "payload" => ["reference"]}}
      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(catalog)))

      assert {:ok, result} = Events.catalog(client)
      assert request(pid).url =~ "/v1/events/catalog"
      entry = result["invoice.paid"]
      assert %Nombaone.EventCatalogEntry{} = entry
      assert entry.payload == ["reference"]
      assert Map.fetch!(entry, :when) == "An invoice is paid"
    end
  end

  describe "Organization" do
    test "retrieve hydrates the deep tenant-settings tree" do
      settings = %{
        "domain" => "organization",
        "billing" => %{
          "rateLimitPerMinute" => 60,
          "monthlyRequestQuota" => nil,
          "settlementMode" => "collect_then_payout",
          "platformFee" => %{"bps" => 150, "minInKobo" => 100, "maxInKobo" => nil},
          "grace" => %{"gracePeriodHours" => 72, "dunningMaxAttempts" => 4},
          "branding" => %{
            "displayName" => "Acme",
            "supportEmail" => "s@acme.co",
            "logoUrl" => nil,
            "primaryColorHex" => "#000"
          }
        },
        "webhook" => %{
          "url" => "https://x",
          "signingSecretPrefix" => "nbo_whsec_ab",
          "configured" => true
        },
        "nombaAccount" => %{"accountRef" => "acc", "status" => "active"}
      }

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(settings)))
      assert {:ok, %Nombaone.TenantSettings{} = ts} = Organization.retrieve(client)
      assert request(pid).url =~ "/v1/organization"

      assert %Nombaone.TenantSettings.Billing{settlement_mode: "collect_then_payout"} = ts.billing
      assert %Nombaone.TenantSettings.PlatformFee{bps: 150} = ts.billing.platform_fee
      assert %Nombaone.TenantSettings.Grace{grace_period_hours: 72} = ts.billing.grace
      assert %Nombaone.TenantSettings.Branding{display_name: "Acme"} = ts.billing.branding
      assert %Nombaone.TenantSettings.Webhook{configured: true} = ts.webhook
      assert %Nombaone.TenantSettings.NombaAccount{account_ref: "acc"} = ts.nomba_account
    end

    test "update PUTs /organization" do
      settings = %{
        "domain" => "organization",
        "billing" => nil,
        "webhook" => nil,
        "nombaAccount" => nil
      }

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(settings)))
      assert {:ok, _} = Organization.update(client, %{settlement_mode: "split_at_collection"})
      assert request(pid).method == :put
      assert body(request(pid)) == %{"settlementMode" => "split_at_collection"}
    end

    test "Organization.Billing retrieve/update PUT /organization/billing" do
      bs = %{
        "domain" => "billing_settings",
        "partialCollectionEnabled" => true,
        "prorationCreditPolicy" => "credit_next_cycle",
        "dunningMaxAttempts" => 4,
        "dunningIntervalsHours" => [24, 72],
        "dunningMaxWindowHours" => 336,
        "gracePeriodHours" => 72,
        "paydayDays" => [25, 30],
        "paydayPullForwardDays" => 3,
        "paydayBiasEnabled" => true,
        "defaultCollectionMethod" => "charge_automatically",
        "commsEnabled" => true
      }

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(bs)))

      assert {:ok, %Nombaone.BillingSettings{dunning_intervals_hours: [24, 72]}} =
               Organization.Billing.retrieve(client)

      assert request(pid).url =~ "/v1/organization/billing"

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(bs)))

      assert {:ok, _} =
               Organization.Billing.update(client, %{
                 payday_bias_enabled: true,
                 payday_days: [25, 28, 30]
               })

      assert request(pid).method == :put
      assert body(request(pid)) == %{"paydayBiasEnabled" => true, "paydayDays" => [25, 28, 30]}
    end
  end

  describe "Metrics" do
    test "billing GETs /metrics/billing and hydrates the funnel" do
      metrics = %{
        "domain" => "billing_metrics",
        "mrrInKobo" => 250_000,
        "activeCount" => 10,
        "voluntaryChurn" => 1,
        "involuntaryChurn" => 0,
        "failedChargeRate" => 0.1,
        "dunningRecoveryRate" => 0.8,
        "dunningFunnel" => %{
          "scheduled" => 2,
          "attempting" => 1,
          "cardUpdateRequired" => 0,
          "rescheduled" => 1,
          "succeeded" => 3,
          "exhausted" => 0
        },
        "windowFrom" => "x",
        "windowTo" => "y"
      }

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(metrics)))

      assert {:ok,
              %Nombaone.BillingMetrics{
                mrr_in_kobo: 250_000,
                dunning_funnel: %Nombaone.DunningFunnel{succeeded: 3}
              }} =
               Metrics.billing(client, %{from: "2026-06-01", to: "2026-07-01"})

      assert request(pid).url =~ "/v1/metrics/billing"
      assert request(pid).url =~ "from=2026-06-01"
    end
  end

  describe "Sandbox" do
    test "create_payment_method POSTs /sandbox/payment-methods" do
      {client, pid} =
        mock(MockTransport.json(201, MockTransport.envelope(@payment_method, status: 201)))

      assert {:ok, %Nombaone.PaymentMethod{}} =
               Sandbox.create_payment_method(client, %{customer_id: "cus_1", behavior: "success"})

      assert request(pid).url =~ "/v1/sandbox/payment-methods"
    end

    test "advance_cycle POSTs the test clock and hydrates the produced invoice" do
      invoice = %{
        "domain" => "invoice",
        "id" => "nbo1inv",
        "customerId" => "c",
        "subscriptionId" => "sub",
        "status" => "paid",
        "billingReason" => "subscription_cycle",
        "subtotalInKobo" => 250_000,
        "discountTotalInKobo" => 0,
        "creditTotalInKobo" => 0,
        "totalInKobo" => 250_000,
        "amountDueInKobo" => 0,
        "amountPaidInKobo" => 250_000,
        "amountRemainingInKobo" => 0,
        "currency" => "NGN",
        "periodStart" => nil,
        "periodEnd" => nil,
        "dueDate" => nil,
        "lineItems" => [],
        "finalizedAt" => "x",
        "paidAt" => "x",
        "voidedAt" => nil,
        "mode" => "sandbox",
        "createdAt" => "x"
      }

      result = %{
        "domain" => "advance_cycle_result",
        "subscriptionId" => "sub_1",
        "outcome" => "paid",
        "invoice" => invoice
      }

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(result)))

      assert {:ok,
              %Nombaone.AdvanceCycleResult{
                outcome: "paid",
                invoice: %Nombaone.Invoice{status: "paid"}
              }} =
               Sandbox.advance_cycle(client, "sub_1")

      assert request(pid).url =~ "/v1/sandbox/subscriptions/sub_1/advance-cycle"
    end

    test "simulate_webhook POSTs /sandbox/webhooks/simulate" do
      sim = %{
        "domain" => "webhook_simulation",
        "event" => "nbo1evt",
        "type" => "invoice.payment_failed",
        "deliveredCount" => 1
      }

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(sim)))

      assert {:ok, %Nombaone.WebhookSimulation{delivered_count: 1}} =
               Sandbox.simulate_webhook(client, %{type: "invoice.payment_failed"})

      assert request(pid).url =~ "/v1/sandbox/webhooks/simulate"
    end

    test "sandbox methods raise locally with a live key, before any network call" do
      # No canned outcomes: if the guard failed to short-circuit, the mock would
      # raise a different error.
      pid = MockTransport.new([])
      client = Nombaone.new("nbo_live_key", transport: MockTransport, transport_options: pid)

      assert_raise ArgumentError, ~r/nbo_sandbox_/, fn ->
        Sandbox.create_payment_method(client, %{customer_id: "cus_1"})
      end

      assert_raise ArgumentError, ~r/nbo_sandbox_/, fn ->
        Sandbox.advance_cycle(client, "sub_1")
      end

      assert MockTransport.request_count(pid) == 0
    end
  end

  defp page, do: %{"limit" => 20, "hasMore" => false, "nextCursor" => nil}
end
