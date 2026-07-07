defmodule Nombaone.CatalogBillingTest do
  use Nombaone.Test.WireCase, async: true

  alias Nombaone.{Coupons, Invoices, Plans, Prices, Subscriptions}

  describe "Plans" do
    @plan %{
      "domain" => "plan",
      "id" => "nbo123456789012pln",
      "name" => "Pro",
      "description" => nil,
      "status" => "active",
      "metadata" => %{},
      "mode" => "sandbox",
      "createdAt" => "2026-07-01T00:00:00.000Z",
      "updatedAt" => "2026-07-01T00:00:00.000Z"
    }

    test "create POSTs /plans" do
      {client, pid} = mock(MockTransport.json(201, MockTransport.envelope(@plan, status: 201)))

      assert {:ok, %Nombaone.Plan{name: "Pro", status: "active"}} =
               Plans.create(client, %{name: "Pro"})

      assert request(pid).method == :post
      assert request(pid).url =~ "/v1/plans"
      assert body(request(pid)) == %{"name" => "Pro"}
    end

    test "retrieve GETs /plans/{id}" do
      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@plan)))
      assert {:ok, %Nombaone.Plan{}} = Plans.retrieve(client, "pln_1")
      assert request(pid).method == :get
      assert request(pid).url =~ "/v1/plans/pln_1"
    end

    test "update PATCHes /plans/{id}" do
      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@plan)))
      assert {:ok, %Nombaone.Plan{}} = Plans.update(client, "pln_1", %{description: nil})
      assert request(pid).method == :patch
      assert body(request(pid)) == %{"description" => nil}
    end

    test "list GETs /plans with filters" do
      {client, pid} =
        mock(MockTransport.json(200, MockTransport.envelope([@plan], pagination: page())))

      assert {:ok, %Nombaone.Page{data: [%Nombaone.Plan{}]}} =
               Plans.list(client, %{status: "active"})

      assert request(pid).url =~ "status=active"
    end

    test "archive POSTs /plans/{id}/archive with an empty body" do
      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@plan)))
      assert {:ok, %Nombaone.Plan{}} = Plans.archive(client, "pln_1")
      assert request(pid).method == :post
      assert request(pid).url =~ "/v1/plans/pln_1/archive"
      assert request(pid).body == "{}"
    end
  end

  describe "Plans.Prices (nested) and Prices" do
    @price %{
      "domain" => "price",
      "id" => "nbo123456789012prc",
      "planId" => "nbo123456789012pln",
      "unitAmountInKobo" => 250_000,
      "currency" => "NGN",
      "interval" => "month",
      "intervalCount" => 1,
      "usageType" => "licensed",
      "billingScheme" => "per_unit",
      "trialPeriodDays" => 0,
      "active" => true,
      "metadata" => %{},
      "mode" => "sandbox",
      "createdAt" => "2026-07-01T00:00:00.000Z"
    }

    test "Plans.Prices.create POSTs /plans/{id}/prices" do
      {client, pid} = mock(MockTransport.json(201, MockTransport.envelope(@price, status: 201)))

      assert {:ok, %Nombaone.Price{unit_amount_in_kobo: 250_000, interval: "month"}} =
               Plans.Prices.create(client, "pln_1", %{
                 unit_amount_in_kobo: 250_000,
                 interval: "month"
               })

      assert request(pid).method == :post
      assert request(pid).url =~ "/v1/plans/pln_1/prices"
      assert body(request(pid)) == %{"unitAmountInKobo" => 250_000, "interval" => "month"}
    end

    test "Plans.Prices.list GETs /plans/{id}/prices" do
      {client, pid} =
        mock(MockTransport.json(200, MockTransport.envelope([@price], pagination: page())))

      assert {:ok, %Nombaone.Page{}} = Plans.Prices.list(client, "pln_1")
      assert request(pid).url =~ "/v1/plans/pln_1/prices"
    end

    test "Prices.retrieve GETs /prices/{id}" do
      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@price)))
      assert {:ok, %Nombaone.Price{}} = Prices.retrieve(client, "prc_1")
      assert request(pid).url =~ "/v1/prices/prc_1"
    end

    test "Prices.list GETs /prices with the planRef filter quirk" do
      {client, pid} =
        mock(MockTransport.json(200, MockTransport.envelope([@price], pagination: page())))

      assert {:ok, %Nombaone.Page{}} = Prices.list(client, %{plan_ref: "pln_1", active: true})
      assert request(pid).url =~ "planRef=pln_1"
      assert request(pid).url =~ "active=true"
    end

    test "Prices.deactivate POSTs /prices/{id}/deactivate" do
      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@price)))
      assert {:ok, %Nombaone.Price{}} = Prices.deactivate(client, "prc_1")
      assert request(pid).method == :post
      assert request(pid).url =~ "/v1/prices/prc_1/deactivate"
    end
  end

  describe "Coupons" do
    @coupon %{
      "domain" => "coupon",
      "id" => "nbo123456789012cpn",
      "code" => "LAUNCH20",
      "duration" => "repeating",
      "amountOffInKobo" => nil,
      "percentOff" => 20,
      "durationInCycles" => 3,
      "redeemBy" => nil,
      "maxRedemptions" => nil,
      "timesRedeemed" => 0,
      "mode" => "sandbox",
      "createdAt" => "2026-07-01T00:00:00.000Z"
    }

    test "create POSTs /coupons" do
      {client, pid} = mock(MockTransport.json(201, MockTransport.envelope(@coupon, status: 201)))

      assert {:ok, %Nombaone.Coupon{code: "LAUNCH20", percent_off: 20}} =
               Coupons.create(client, %{
                 code: "LAUNCH20",
                 percent_off: 20,
                 duration: "repeating",
                 duration_in_cycles: 3
               })

      assert body(request(pid)) == %{
               "code" => "LAUNCH20",
               "percentOff" => 20,
               "duration" => "repeating",
               "durationInCycles" => 3
             }
    end

    test "retrieve/update/list hit the right routes" do
      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@coupon)))
      assert {:ok, _} = Coupons.retrieve(client, "cpn_1")
      assert request(pid).url =~ "/v1/coupons/cpn_1"

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@coupon)))
      assert {:ok, _} = Coupons.update(client, "cpn_1", %{max_redemptions: 100})
      assert request(pid).method == :patch
      assert body(request(pid)) == %{"maxRedemptions" => 100}

      {client, pid} =
        mock(MockTransport.json(200, MockTransport.envelope([@coupon], pagination: page())))

      assert {:ok, %Nombaone.Page{}} = Coupons.list(client)
      assert request(pid).url =~ "/v1/coupons"
    end
  end

  describe "Invoices" do
    @invoice %{
      "domain" => "invoice",
      "id" => "nbo123456789012inv",
      "customerId" => "nbo123456789012cus",
      "subscriptionId" => "nbo123456789012sub",
      "status" => "open",
      "billingReason" => "subscription_cycle",
      "subtotalInKobo" => 250_000,
      "discountTotalInKobo" => 0,
      "creditTotalInKobo" => 0,
      "totalInKobo" => 250_000,
      "amountDueInKobo" => 250_000,
      "amountPaidInKobo" => 0,
      "amountRemainingInKobo" => 250_000,
      "currency" => "NGN",
      "periodStart" => nil,
      "periodEnd" => nil,
      "dueDate" => nil,
      "lineItems" => [
        %{
          "id" => "li_1",
          "kind" => "subscription",
          "description" => "Pro",
          "amountInKobo" => 250_000,
          "quantity" => 1
        }
      ],
      "finalizedAt" => nil,
      "paidAt" => nil,
      "voidedAt" => nil,
      "mode" => "sandbox",
      "createdAt" => "2026-07-01T00:00:00.000Z"
    }

    test "retrieve hydrates nested line items" do
      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@invoice)))

      assert {:ok,
              %Nombaone.Invoice{line_items: [%Nombaone.InvoiceLineItem{amount_in_kobo: 250_000}]}} =
               Invoices.retrieve(client, "inv_1")

      assert request(pid).url =~ "/v1/invoices/inv_1"
    end

    test "list applies the status filter" do
      {client, pid} =
        mock(MockTransport.json(200, MockTransport.envelope([@invoice], pagination: page())))

      assert {:ok, %Nombaone.Page{}} = Invoices.list(client, %{status: "open"})
      assert request(pid).url =~ "status=open"
    end

    test "void POSTs /invoices/{id}/void" do
      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@invoice)))
      assert {:ok, %Nombaone.Invoice{}} = Invoices.void(client, "inv_1", %{comment: "duplicate"})
      assert request(pid).method == :post
      assert request(pid).url =~ "/v1/invoices/inv_1/void"
      assert body(request(pid)) == %{"comment" => "duplicate"}
    end
  end

  describe "Subscriptions" do
    @subscription %{
      "domain" => "subscription",
      "id" => "nbo123456789012sub",
      "customerId" => "nbo123456789012cus",
      "priceId" => "nbo123456789012prc",
      "status" => "active",
      "collectionMethod" => "charge_automatically",
      "currentPeriodIndex" => 0,
      "currentPeriodStart" => nil,
      "currentPeriodEnd" => nil,
      "trialStart" => nil,
      "trialEnd" => nil,
      "cancelAtPeriodEnd" => false,
      "canceledAt" => nil,
      "endedAt" => nil,
      "cancellationReason" => nil,
      "defaultPaymentMethodId" => nil,
      "items" => [%{"id" => "si_1", "priceId" => "nbo123456789012prc", "quantity" => 1}],
      "latestInvoiceId" => nil,
      "currency" => "NGN",
      "mode" => "sandbox",
      "createdAt" => "2026-07-01T00:00:00.000Z"
    }

    test "create POSTs /subscriptions with an idempotency key and hydrates items" do
      {client, pid} =
        mock(MockTransport.json(201, MockTransport.envelope(@subscription, status: 201)))

      assert {:ok,
              %Nombaone.Subscription{
                status: "active",
                items: [%Nombaone.SubscriptionItem{quantity: 1}]
              }} =
               Subscriptions.create(client, %{customer_id: "cus_1", price_id: "prc_1"})

      assert request(pid).method == :post
      assert body(request(pid)) == %{"customerId" => "cus_1", "priceId" => "prc_1"}
      assert header(request(pid), "idempotency-key") != nil
    end

    test "lifecycle mutations hit the right routes" do
      for {fun, args, method, path_suffix} <- [
            {:retrieve, ["sub_1"], :get, ""},
            {:pause, ["sub_1", %{max_days: 7}], :post, "/pause"},
            {:resume, ["sub_1"], :post, "/resume"},
            {:cancel, ["sub_1", %{mode: "at_period_end"}], :post, "/cancel"},
            {:resubscribe, ["sub_1"], :post, "/resubscribe"},
            {:change, ["sub_1", %{price_id: "prc_2"}], :post, "/change"},
            {:remove_discount, ["sub_1"], :delete, "/discount"}
          ] do
        {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@subscription)))
        assert {:ok, _} = apply(Subscriptions, fun, [client | args])
        req = request(pid)
        assert req.method == method
        assert req.url =~ "/v1/subscriptions/sub_1#{path_suffix}"
      end
    end

    test "update PATCHes /subscriptions/{id}" do
      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@subscription)))

      assert {:ok, _} =
               Subscriptions.update(client, "sub_1", %{default_payment_method_id: "pmt_1"})

      assert request(pid).method == :patch
      assert body(request(pid)) == %{"defaultPaymentMethodId" => "pmt_1"}
    end

    test "list and list_events return pages" do
      {client, pid} =
        mock(MockTransport.json(200, MockTransport.envelope([@subscription], pagination: page())))

      assert {:ok, %Nombaone.Page{}} = Subscriptions.list(client, %{customer_id: "cus_1"})
      assert request(pid).url =~ "customerId=cus_1"

      event = %{
        "domain" => "event",
        "id" => "nbo1evt",
        "type" => "subscription.created",
        "payload" => %{},
        "createdAt" => "2026-07-01T00:00:00.000Z"
      }

      {client, pid} =
        mock(MockTransport.json(200, MockTransport.envelope([event], pagination: page())))

      assert {:ok, %Nombaone.Page{data: [%Nombaone.DomainEvent{}]}} =
               Subscriptions.list_events(client, "sub_1")

      assert request(pid).url =~ "/v1/subscriptions/sub_1/events"
    end

    test "apply_discount POSTs /subscriptions/{id}/discount" do
      discount = %{
        "domain" => "discount",
        "id" => "nbo1dsc",
        "couponId" => "c",
        "customerId" => nil,
        "subscriptionId" => "sub_1",
        "status" => "active",
        "cyclesRemaining" => nil,
        "startAt" => "x",
        "endAt" => nil,
        "mode" => "sandbox",
        "createdAt" => "x"
      }

      {client, pid} = mock(MockTransport.json(201, MockTransport.envelope(discount, status: 201)))

      assert {:ok, %Nombaone.Discount{}} =
               Subscriptions.apply_discount(client, "sub_1", %{coupon: "LAUNCH20"})

      assert request(pid).url =~ "/v1/subscriptions/sub_1/discount"
    end

    test "update_payment_method returns a PaymentMethod (runtime truth)" do
      pm = %{
        "domain" => "payment_method",
        "id" => "nbo1pmt",
        "customerId" => "cus_1",
        "kind" => "card",
        "status" => "active",
        "isDefault" => true,
        "brand" => "visa",
        "last4" => "4242",
        "expMonth" => 12,
        "expYear" => 2030,
        "mode" => "sandbox",
        "createdAt" => "x",
        "updatedAt" => "x"
      }

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(pm)))

      assert {:ok, %Nombaone.PaymentMethod{kind: "card", last4: "4242"}} =
               Subscriptions.update_payment_method(client, "sub_1", %{
                 payment_method_reference: "pmt_1"
               })

      assert request(pid).method == :post
      assert request(pid).url =~ "/v1/subscriptions/sub_1/payment-method"
    end

    test "retrieve_upcoming_invoice hydrates line items" do
      upcoming = %{
        "domain" => "upcoming_invoice",
        "subscriptionId" => "sub_1",
        "periodIndex" => 1,
        "periodStart" => "x",
        "periodEnd" => "y",
        "billingReason" => "subscription_cycle",
        "subtotalInKobo" => 250_000,
        "totalInKobo" => 250_000,
        "amountDueInKobo" => 250_000,
        "currency" => "NGN",
        "lineItems" => [
          %{
            "id" => "li",
            "kind" => "subscription",
            "description" => "Pro",
            "amountInKobo" => 250_000,
            "quantity" => 1
          }
        ],
        "mode" => "sandbox"
      }

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(upcoming)))

      assert {:ok, %Nombaone.UpcomingInvoice{line_items: [%Nombaone.InvoiceLineItem{}]}} =
               Subscriptions.retrieve_upcoming_invoice(client, "sub_1")

      assert request(pid).url =~ "/v1/subscriptions/sub_1/upcoming-invoice"
    end
  end

  describe "Subscriptions.Schedule" do
    @schedule %{
      "domain" => "subscription_schedule",
      "id" => "nbo1sch",
      "subscriptionId" => "sub_1",
      "status" => "active",
      "phases" => [
        %{"startIndex" => 1, "priceId" => "prc_2", "quantity" => 1, "consumedAt" => nil}
      ],
      "mode" => "sandbox",
      "createdAt" => "x",
      "updatedAt" => "y"
    }

    test "create/retrieve/release map to /schedule" do
      {client, pid} =
        mock(MockTransport.json(201, MockTransport.envelope(@schedule, status: 201)))

      assert {:ok, %Nombaone.SubscriptionSchedule{phases: [%Nombaone.SchedulePhase{}]}} =
               Subscriptions.Schedule.create(client, "sub_1", %{price_id: "prc_2"})

      assert request(pid).method == :post
      assert request(pid).url =~ "/v1/subscriptions/sub_1/schedule"

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@schedule)))
      assert {:ok, _} = Subscriptions.Schedule.retrieve(client, "sub_1")
      assert request(pid).method == :get

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@schedule)))
      assert {:ok, _} = Subscriptions.Schedule.release(client, "sub_1")
      assert request(pid).method == :delete
    end
  end

  describe "Subscriptions.Dunning" do
    test "retrieve hydrates the dunning state with attempts" do
      attempt = %{
        "domain" => "dunning_attempt",
        "id" => "nbo1dun",
        "attemptNumber" => 1,
        "status" => "scheduled",
        "branch" => "reschedule",
        "railKey" => nil,
        "failureReason" => nil,
        "gatewayMessage" => nil,
        "outcome" => nil,
        "scheduledAt" => "x",
        "executedAt" => nil,
        "nextAttemptAt" => nil,
        "createdAt" => "x"
      }

      state = %{
        "domain" => "dunning_state",
        "subscriptionRef" => "sub_1",
        "invoiceRef" => "inv_1",
        "status" => "scheduled",
        "attemptsUsed" => 1,
        "maxAttempts" => 4,
        "nextAttemptAt" => "x",
        "graceAccessUntil" => "y",
        "attempts" => [attempt]
      }

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(state)))

      assert {:ok,
              %Nombaone.DunningState{
                grace_access_until: "y",
                attempts: [%Nombaone.DunningAttempt{attempt_number: 1}]
              }} =
               Subscriptions.Dunning.retrieve(client, "sub_1")

      assert request(pid).url =~ "/v1/subscriptions/sub_1/dunning"
    end

    test "list_attempts pages /dunning/attempts" do
      {client, pid} =
        mock(MockTransport.json(200, MockTransport.envelope([], pagination: page())))

      assert {:ok, %Nombaone.Page{}} = Subscriptions.Dunning.list_attempts(client, "sub_1")
      assert request(pid).url =~ "/v1/subscriptions/sub_1/dunning/attempts"
    end
  end

  defp page, do: %{"limit" => 20, "hasMore" => false, "nextCursor" => nil}
end
