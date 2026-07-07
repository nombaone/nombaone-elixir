defmodule Nombaone.HTTPTest do
  use ExUnit.Case, async: true

  alias Nombaone.HTTP
  alias Nombaone.Test.MockTransport

  defp client(outcomes) do
    pid = MockTransport.new(outcomes)
    {Nombaone.new("nbo_sandbox_key", transport: MockTransport, transport_options: pid), pid}
  end

  defp header(request, name) do
    Enum.find_value(request.headers, fn {k, v} -> if k == name, do: v end)
  end

  describe "request building" do
    test "builds the URL with the /v1 prefix, applied exactly once" do
      {c, pid} = client([MockTransport.json(200, MockTransport.envelope(%{"id" => "x"}))])
      HTTP.request(c, %{method: :get, path: "/customers"})

      [req] = MockTransport.requests(pid)
      assert req.url == "https://sandbox.api.nombaone.xyz/v1/customers"
      assert req.method == :get
    end

    test "appends camelized, stringified query params" do
      {c, pid} = client([MockTransport.json(200, MockTransport.envelope([]))])
      HTTP.request(c, %{method: :get, path: "/customers", query: %{customer_id: "c", limit: 20}})

      [req] = MockTransport.requests(pid)
      assert req.url =~ "customerId=c"
      assert req.url =~ "limit=20"
    end

    test "sets the standard headers" do
      {c, pid} = client([MockTransport.json(200, MockTransport.envelope(%{}))])
      HTTP.request(c, %{method: :get, path: "/x"})

      [req] = MockTransport.requests(pid)
      assert header(req, "authorization") == "Bearer nbo_sandbox_key"
      assert header(req, "accept") == "application/json"
      assert header(req, "user-agent") == "nombaone-elixir/#{Nombaone.version()}"
    end

    test "camelizes and JSON-encodes the body, sending content-type" do
      {c, pid} = client([MockTransport.json(201, MockTransport.envelope(%{}))])

      HTTP.request(c, %{method: :post, path: "/x", body: %{amount_in_kobo: 100, source: "manual"}})

      [req] = MockTransport.requests(pid)
      assert header(req, "content-type") == "application/json"
      assert Jason.decode!(req.body) == %{"amountInKobo" => 100, "source" => "manual"}
    end

    test "an empty body map serializes to {} (never [])" do
      {c, pid} = client([MockTransport.json(200, MockTransport.envelope(%{}))])
      HTTP.request(c, %{method: :post, path: "/x/pause", body: %{}})

      [req] = MockTransport.requests(pid)
      assert req.body == "{}"
    end

    test "GET carries no body and no content-type" do
      {c, pid} = client([MockTransport.json(200, MockTransport.envelope(%{}))])
      HTTP.request(c, %{method: :get, path: "/x"})

      [req] = MockTransport.requests(pid)
      assert req.body == nil
      assert header(req, "content-type") == nil
    end
  end

  describe "idempotency" do
    test "adds an Idempotency-Key to POSTs" do
      {c, pid} = client([MockTransport.json(201, MockTransport.envelope(%{}))])
      HTTP.request(c, %{method: :post, path: "/x", body: %{}})

      [req] = MockTransport.requests(pid)
      assert header(req, "idempotency-key") =~ ~r/\A[0-9a-f-]{36}\z/
    end

    test "does not add an Idempotency-Key to GETs" do
      {c, pid} = client([MockTransport.json(200, MockTransport.envelope(%{}))])
      HTTP.request(c, %{method: :get, path: "/x"})

      [req] = MockTransport.requests(pid)
      assert header(req, "idempotency-key") == nil
    end

    test "honors a caller-supplied idempotency key" do
      {c, pid} = client([MockTransport.json(201, MockTransport.envelope(%{}))])

      HTTP.request(c, %{
        method: :post,
        path: "/x",
        body: %{},
        options: [idempotency_key: "my-key"]
      })

      [req] = MockTransport.requests(pid)
      assert header(req, "idempotency-key") == "my-key"
    end

    test "REUSES the same Idempotency-Key across an automatic retry (money-safety)" do
      {c, pid} =
        client([
          MockTransport.json(
            500,
            MockTransport.error_envelope("SYSTEM_INTERNAL_ERROR", status: 500)
          ),
          MockTransport.json(201, MockTransport.envelope(%{"id" => "x"}, status: 201))
        ])

      assert {:ok, _} = HTTP.request(c, %{method: :post, path: "/x", body: %{}})

      [first, second] = MockTransport.requests(pid)
      assert header(first, "idempotency-key") == header(second, "idempotency-key")
      assert header(first, "idempotency-key") != nil
    end
  end

  describe "retries" do
    test "retries 500, 429, and 408, then succeeds" do
      for status <- [500, 429, 408] do
        {c, pid} =
          client([
            MockTransport.json(status, MockTransport.error_envelope("X", status: status)),
            MockTransport.json(200, MockTransport.envelope(%{"ok" => true}))
          ])

        assert {:ok, result} = HTTP.request(c, %{method: :get, path: "/x"})
        assert result.data == %{"ok" => true}
        assert MockTransport.request_count(pid) == 2
      end
    end

    test "retries 409 only when the code is IDEMPOTENCY_IN_PROGRESS" do
      {c, pid} =
        client([
          MockTransport.json(
            409,
            MockTransport.error_envelope("IDEMPOTENCY_IN_PROGRESS", status: 409)
          ),
          MockTransport.json(201, MockTransport.envelope(%{"id" => "x"}))
        ])

      assert {:ok, _} = HTTP.request(c, %{method: :post, path: "/x", body: %{}})
      assert MockTransport.request_count(pid) == 2
    end

    test "does not retry a plain 409 conflict" do
      {c, pid} =
        client([
          MockTransport.json(
            409,
            MockTransport.error_envelope("CUSTOMER_EMAIL_TAKEN", status: 409)
          )
        ])

      assert {:error, %Nombaone.ConflictError{}} =
               HTTP.request(c, %{method: :post, path: "/x", body: %{}})

      assert MockTransport.request_count(pid) == 1
    end

    test "does not retry other 4xx errors" do
      {c, pid} =
        client([
          MockTransport.json(
            422,
            MockTransport.error_envelope("CLIENT_VALIDATION_FAILED", status: 422)
          )
        ])

      assert {:error, %Nombaone.ValidationError{}} =
               HTTP.request(c, %{method: :post, path: "/x", body: %{}})

      assert MockTransport.request_count(pid) == 1
    end

    test "retries transport timeouts and connection failures" do
      {c, pid} =
        client([
          {:error, {:timeout, :timeout}},
          {:error, {:connection, :econnrefused}},
          MockTransport.json(200, MockTransport.envelope(%{"ok" => true}))
        ])

      assert {:ok, _} = HTTP.request(c, %{method: :get, path: "/x"})
      assert MockTransport.request_count(pid) == 3
    end

    test "gives up after max_retries and returns a typed error" do
      {c, pid} =
        client([
          MockTransport.json(
            500,
            MockTransport.error_envelope("SYSTEM_INTERNAL_ERROR", status: 500)
          ),
          MockTransport.json(
            500,
            MockTransport.error_envelope("SYSTEM_INTERNAL_ERROR", status: 500)
          ),
          MockTransport.json(
            500,
            MockTransport.error_envelope("SYSTEM_INTERNAL_ERROR", status: 500)
          )
        ])

      assert {:error, %Nombaone.ServerError{status: 500}} =
               HTTP.request(c, %{method: :get, path: "/x"})

      # default max_retries = 2 → 3 attempts total
      assert MockTransport.request_count(pid) == 3
    end

    test "honors a per-call max_retries of 0 (fail fast)" do
      {c, pid} =
        client([
          MockTransport.json(
            503,
            MockTransport.error_envelope("SYSTEM_UPSTREAM_ERROR", status: 503)
          )
        ])

      assert {:error, %Nombaone.ServerError{}} =
               HTTP.request(c, %{method: :get, path: "/x", options: [max_retries: 0]})

      assert MockTransport.request_count(pid) == 1
    end

    test "surfaces a timeout as a TimeoutError after exhausting retries" do
      {c, _pid} = client([{:error, {:timeout, :timeout}}])

      assert {:error, %Nombaone.TimeoutError{}} =
               HTTP.request(c, %{method: :get, path: "/x", options: [max_retries: 0]})
    end
  end

  describe "responses" do
    test "treats any 2xx as success (including a 201 create)" do
      {c, _pid} =
        client([MockTransport.json(201, MockTransport.envelope(%{"id" => "x"}, status: 201))])

      assert {:ok, result} = HTTP.request(c, %{method: :post, path: "/x", body: %{}})
      assert result.data == %{"id" => "x"}
      assert result.status == 201
    end

    test "returns a ServerError when a 2xx body is not a valid envelope" do
      {c, _pid} = client([MockTransport.json(200, "<html>proxy error</html>")])

      assert {:error, %Nombaone.APIError{code: "SYSTEM_INTERNAL_ERROR"}} =
               HTTP.request(c, %{method: :get, path: "/x"})
    end

    test "degrades a non-JSON error body to a typed error with a default code" do
      {c, _pid} = client([MockTransport.json(502, "<html>bad gateway</html>")])

      assert {:error, %Nombaone.ServerError{code: "SYSTEM_UPSTREAM_ERROR", status: 502}} =
               HTTP.request(c, %{method: :get, path: "/x", options: [max_retries: 0]})
    end

    test "exposes the request id" do
      {c, _pid} =
        client([MockTransport.json(200, MockTransport.envelope(%{}, request_id: "req_42"))])

      assert {:ok, result} = HTTP.request(c, %{method: :get, path: "/x"})
      assert result.request_id == "req_42"
    end
  end

  describe "header merging" do
    test "merges default headers and per-call headers, with per-call winning" do
      pid = MockTransport.new([MockTransport.json(200, MockTransport.envelope(%{}))])

      c =
        Nombaone.new("nbo_sandbox_key",
          transport: MockTransport,
          transport_options: pid,
          default_headers: %{"x-app" => "default", "x-keep" => "yes"}
        )

      HTTP.request(c, %{method: :get, path: "/x", options: [headers: %{"x-app" => "override"}]})

      [req] = MockTransport.requests(pid)
      assert header(req, "x-app") == "override"
      assert header(req, "x-keep") == "yes"
    end

    test "a nil per-call header value strips an SDK default" do
      {c, pid} = client([MockTransport.json(200, MockTransport.envelope(%{}))])
      HTTP.request(c, %{method: :get, path: "/x", options: [headers: %{"accept" => nil}]})

      [req] = MockTransport.requests(pid)
      assert header(req, "accept") == nil
    end
  end
end
