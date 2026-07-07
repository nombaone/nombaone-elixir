defmodule Nombaone.EnvelopeTest do
  use ExUnit.Case, async: true

  alias Nombaone.Envelope

  test "parses a single-resource success envelope" do
    body = %{
      "success" => true,
      "statusCode" => 200,
      "data" => %{"id" => "nbo…cus"},
      "meta" => %{"requestId" => "req_1"}
    }

    assert {:ok, parsed} = Envelope.parse_success(body, %{})
    assert parsed.data == %{"id" => "nbo…cus"}
    assert parsed.request_id == "req_1"
    assert parsed.pagination == nil
  end

  test "parses the top-level pagination block on a list envelope" do
    body = %{
      "success" => true,
      "data" => [%{"id" => "a"}],
      "pagination" => %{"limit" => 20, "hasMore" => true, "nextCursor" => "cur_2"},
      "meta" => %{"requestId" => "req_2"}
    }

    assert {:ok, parsed} = Envelope.parse_success(body, %{})
    assert parsed.pagination == %{limit: 20, has_more: true, next_cursor: "cur_2"}
  end

  test "falls back to the x-request-id header when meta is absent" do
    body = %{"success" => true, "data" => %{}}
    assert {:ok, parsed} = Envelope.parse_success(body, %{"x-request-id" => "req_hdr"})
    assert parsed.request_id == "req_hdr"
  end

  test "rejects a non-envelope body" do
    assert Envelope.parse_success(%{"success" => false, "data" => %{}}, %{}) == :error
    assert Envelope.parse_success(%{"success" => true}, %{}) == :error
    assert Envelope.parse_success("not json object", %{}) == :error
    assert Envelope.parse_success(nil, %{}) == :error
  end

  test "does not crash when meta is not a map" do
    body = %{"success" => true, "data" => %{}, "meta" => "oops"}
    assert {:ok, parsed} = Envelope.parse_success(body, %{})
    assert parsed.request_id == ""
  end
end
