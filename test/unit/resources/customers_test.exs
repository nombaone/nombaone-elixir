defmodule Nombaone.CustomersTest do
  use ExUnit.Case, async: true

  alias Nombaone.Customers
  alias Nombaone.Test.MockTransport

  @customer %{
    "domain" => "customer",
    "id" => "nbo123456789012cus",
    "email" => "ada@example.com",
    "name" => "Ada Lovelace",
    "phone" => nil,
    "metadata" => %{"crmId" => "crm_812"},
    "mode" => "sandbox",
    "createdAt" => "2026-07-01T00:00:00.000Z",
    "updatedAt" => "2026-07-01T00:00:00.000Z"
  }

  defp mock(response) do
    pid = MockTransport.new([response])
    client = Nombaone.new("nbo_sandbox_key", transport: MockTransport, transport_options: pid)
    {client, pid}
  end

  defp request(pid), do: pid |> MockTransport.requests() |> hd()

  defp header(request, name),
    do: Enum.find_value(request.headers, fn {k, v} -> if k == name, do: v end)

  describe "create/3" do
    test "POSTs to /customers with a camelized body and returns a Customer" do
      {client, pid} =
        mock(MockTransport.json(201, MockTransport.envelope(@customer, status: 201)))

      assert {:ok, %Nombaone.Customer{} = customer} =
               Customers.create(client, %{email: "ada@example.com", name: "Ada Lovelace"})

      req = request(pid)
      assert req.method == :post
      assert req.url == "https://sandbox.api.nombaone.xyz/v1/customers"
      assert Jason.decode!(req.body) == %{"email" => "ada@example.com", "name" => "Ada Lovelace"}
      assert header(req, "idempotency-key") != nil

      assert customer.email == "ada@example.com"
      assert customer.mode == "sandbox"
      assert customer.phone == nil
      assert customer.__raw__ == @customer
    end
  end

  describe "retrieve/3" do
    test "GETs /customers/{id}" do
      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@customer)))

      assert {:ok, %Nombaone.Customer{id: "nbo123456789012cus"}} =
               Customers.retrieve(client, "nbo123456789012cus")

      req = request(pid)
      assert req.method == :get
      assert req.url == "https://sandbox.api.nombaone.xyz/v1/customers/nbo123456789012cus"
      assert req.body == nil
    end
  end

  describe "update/4" do
    test "PATCHes /customers/{id}, sending an explicit nil to clear a field" do
      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@customer)))
      assert {:ok, %Nombaone.Customer{}} = Customers.update(client, "cus_1", %{phone: nil})

      req = request(pid)
      assert req.method == :patch
      assert req.url =~ "/v1/customers/cus_1"
      assert Jason.decode!(req.body) == %{"phone" => nil}
    end
  end

  describe "list/3" do
    test "GETs /customers with camelized query filters and returns a Page" do
      {client, pid} =
        mock(
          MockTransport.json(200, MockTransport.envelope([@customer], pagination: pagination()))
        )

      assert {:ok, %Nombaone.Page{data: [%Nombaone.Customer{}]}} =
               Customers.list(client, %{email: "ada@example.com", limit: 10})

      req = request(pid)
      assert req.method == :get
      assert req.url =~ "email=ada%40example.com"
      assert req.url =~ "limit=10"
    end
  end

  describe "discounts" do
    @discount %{
      "domain" => "discount",
      "id" => "nbo123456789012dsc",
      "couponId" => "nbo123456789012cpn",
      "customerId" => "nbo123456789012cus",
      "subscriptionId" => nil,
      "status" => "active",
      "cyclesRemaining" => nil,
      "startAt" => "2026-07-01T00:00:00.000Z",
      "endAt" => nil,
      "mode" => "sandbox",
      "createdAt" => "2026-07-01T00:00:00.000Z"
    }

    test "apply_discount/4 POSTs to /customers/{id}/discount" do
      {client, pid} =
        mock(MockTransport.json(201, MockTransport.envelope(@discount, status: 201)))

      assert {:ok, %Nombaone.Discount{coupon_id: "nbo123456789012cpn", status: "active"}} =
               Customers.apply_discount(client, "cus_1", %{coupon: "LAUNCH20"})

      req = request(pid)
      assert req.method == :post
      assert req.url =~ "/v1/customers/cus_1/discount"
      assert Jason.decode!(req.body) == %{"coupon" => "LAUNCH20"}
    end

    test "remove_discount/3 DELETEs /customers/{id}/discount" do
      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@discount)))
      assert {:ok, %Nombaone.Discount{}} = Customers.remove_discount(client, "cus_1")

      req = request(pid)
      assert req.method == :delete
      assert req.url =~ "/v1/customers/cus_1/discount"
    end
  end

  describe "credit" do
    @grant %{
      "domain" => "credit_grant",
      "id" => "nbo123456789012crg",
      "customerId" => "nbo123456789012cus",
      "amountInKobo" => 250_000,
      "remainingInKobo" => 250_000,
      "source" => "goodwill",
      "sourceReference" => nil,
      "mode" => "sandbox",
      "voidedAt" => nil,
      "createdAt" => "2026-07-01T00:00:00.000Z"
    }

    test "grant_credit/4 POSTs to /customers/{id}/credit with an idempotency key" do
      {client, pid} = mock(MockTransport.json(201, MockTransport.envelope(@grant, status: 201)))

      assert {:ok, %Nombaone.CreditGrant{amount_in_kobo: 250_000, source: "goodwill"}} =
               Customers.grant_credit(client, "cus_1", %{
                 amount_in_kobo: 250_000,
                 source: "goodwill"
               })

      req = request(pid)
      assert req.method == :post
      assert req.url =~ "/v1/customers/cus_1/credit"
      assert Jason.decode!(req.body) == %{"amountInKobo" => 250_000, "source" => "goodwill"}
      assert header(req, "idempotency-key") != nil
    end

    test "retrieve_credit_balance/3 GETs /credit and hydrates nested grants" do
      balance = %{
        "domain" => "credit_balance",
        "customerId" => "nbo123456789012cus",
        "balanceInKobo" => 250_000,
        "grants" => [@grant]
      }

      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(balance)))

      assert {:ok, %Nombaone.CreditBalance{balance_in_kobo: 250_000, grants: [grant]}} =
               Customers.retrieve_credit_balance(client, "cus_1")

      assert %Nombaone.CreditGrant{id: "nbo123456789012crg"} = grant

      req = request(pid)
      assert req.method == :get
      assert req.url =~ "/v1/customers/cus_1/credit"
    end

    test "void_credit/4 DELETEs /customers/{id}/credit/{grantId}" do
      {client, pid} = mock(MockTransport.json(200, MockTransport.envelope(@grant)))
      assert {:ok, %Nombaone.CreditGrant{}} = Customers.void_credit(client, "cus_1", "crg_1")

      req = request(pid)
      assert req.method == :delete
      assert req.url =~ "/v1/customers/cus_1/credit/crg_1"
    end
  end

  describe "bang variants" do
    test "return the value directly on success" do
      {client, _pid} = mock(MockTransport.json(200, MockTransport.envelope(@customer)))
      assert %Nombaone.Customer{email: "ada@example.com"} = Customers.retrieve!(client, "cus_1")
    end

    test "raise the typed error on failure" do
      {client, _pid} =
        mock(
          MockTransport.json(
            404,
            MockTransport.error_envelope("CUSTOMER_NOT_FOUND",
              status: 404,
              message: "No such customer",
              hint: "Check the id"
            )
          )
        )

      assert_raise Nombaone.NotFoundError, "No such customer — Check the id", fn ->
        Customers.retrieve!(client, "cus_missing")
      end
    end
  end

  defp pagination, do: %{"limit" => 20, "hasMore" => false, "nextCursor" => nil}
end
