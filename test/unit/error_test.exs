defmodule Nombaone.ErrorTest do
  use ExUnit.Case, async: true

  alias Nombaone.Error

  defp error_body(code, opts \\ []) do
    %{
      "success" => false,
      "error" =>
        %{"code" => code, "message" => Keyword.get(opts, :message, "boom")}
        |> maybe_put("hint", Keyword.get(opts, :hint))
        |> maybe_put("docUrl", Keyword.get(opts, :doc_url))
        |> maybe_put("fields", Keyword.get(opts, :fields)),
      "meta" => %{"requestId" => Keyword.get(opts, :request_id, "req_1")}
    }
  end

  defp maybe_put(map, _k, nil), do: map
  defp maybe_put(map, k, v), do: Map.put(map, k, v)

  describe "from_response/3 struct selection" do
    test "maps each status to its typed struct" do
      assert %Nombaone.BadRequestError{} = Error.from_response(400, error_body("X"), %{})
      assert %Nombaone.AuthenticationError{} = Error.from_response(401, error_body("X"), %{})
      assert %Nombaone.PermissionDeniedError{} = Error.from_response(403, error_body("X"), %{})
      assert %Nombaone.NotFoundError{} = Error.from_response(404, error_body("X"), %{})
      assert %Nombaone.ConflictError{} = Error.from_response(409, error_body("X"), %{})
      assert %Nombaone.ValidationError{} = Error.from_response(422, error_body("X"), %{})
      assert %Nombaone.RateLimitError{} = Error.from_response(429, error_body("X"), %{})
      assert %Nombaone.ServerError{} = Error.from_response(500, error_body("X"), %{})
      assert %Nombaone.ServerError{} = Error.from_response(503, error_body("X"), %{})
      assert %Nombaone.APIError{} = Error.from_response(418, error_body("X"), %{})
    end
  end

  describe "from_response/3 payload" do
    test "carries code, message, hint, doc_url, and request_id" do
      body =
        error_body("CUSTOMER_NOT_FOUND",
          message: "No such customer",
          hint: "Check the id",
          doc_url: "https://docs.nombaone.xyz/errors#CUSTOMER_NOT_FOUND"
        )

      error = Error.from_response(404, body, %{})
      assert error.code == "CUSTOMER_NOT_FOUND"
      assert error.hint == "Check the id"
      assert error.doc_url == "https://docs.nombaone.xyz/errors#CUSTOMER_NOT_FOUND"
      assert error.request_id == "req_1"
    end

    test "renders the hint into the exception message" do
      error =
        Error.from_response(404, error_body("X", message: "Not found", hint: "Try again"), %{})

      assert Exception.message(error) == "Not found — Try again"
    end

    test "renders just the message when there is no hint" do
      error = Error.from_response(404, error_body("X", message: "Not found"), %{})
      assert Exception.message(error) == "Not found"
    end

    test "exposes per-field validation errors on 422" do
      body = error_body("CLIENT_VALIDATION_FAILED", fields: %{"email" => ["is invalid"]})
      error = Error.from_response(422, body, %{})
      assert error.fields == %{"email" => ["is invalid"]}
    end

    test "reads rate-limit metadata from headers on 429" do
      headers = %{
        "retry-after" => "30",
        "x-ratelimit-limit" => "60",
        "x-ratelimit-remaining" => "0"
      }

      error = Error.from_response(429, error_body("RATE_LIMIT_EXCEEDED"), headers)
      assert error.retry_after == 30
      assert error.limit == 60
      assert error.remaining == 0
    end
  end

  describe "from_response/3 degradation" do
    test "falls back to a default code per status when the body is not JSON" do
      assert Error.from_response(404, nil, %{}).code == "CLIENT_RESOURCE_NOT_FOUND"
      assert Error.from_response(401, nil, %{}).code == "API_KEY_INVALID"
      assert Error.from_response(422, nil, %{}).code == "CLIENT_VALIDATION_FAILED"
      assert Error.from_response(502, nil, %{}).code == "SYSTEM_UPSTREAM_ERROR"
      assert Error.from_response(500, nil, %{}).code == "SYSTEM_INTERNAL_ERROR"
    end

    test "uses the x-request-id header when the body carries no meta" do
      error = Error.from_response(500, nil, %{"x-request-id" => "req_hdr"})
      assert error.request_id == "req_hdr"
    end

    test "does not crash on a body whose meta is not a map" do
      body = %{"success" => false, "error" => %{"code" => "X", "message" => "m"}, "meta" => "bad"}
      error = Error.from_response(500, body, %{})
      assert error.code == "X"
    end
  end

  describe "public_error_codes/0" do
    test "vendors the 72 public codes, including API_KEY_HOST_MISMATCH and QUOTA_EXCEEDED" do
      codes = Error.public_error_codes()
      assert length(codes) == 72
      assert "API_KEY_HOST_MISMATCH" in codes
      assert "QUOTA_EXCEEDED" in codes
      assert "SYSTEM_INTERNAL_ERROR" in codes
    end
  end

  test "the error structs are raisable exceptions" do
    assert_raise Nombaone.NotFoundError, "Not found — fix it", fn ->
      raise Error.from_response(404, error_body("X", message: "Not found", hint: "fix it"), %{})
    end
  end
end
