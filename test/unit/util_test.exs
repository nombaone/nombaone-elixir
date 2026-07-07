defmodule Nombaone.UtilTest do
  use ExUnit.Case, async: true

  alias Nombaone.Util

  describe "camelize/1" do
    test "converts snake_case atoms and strings to camelCase" do
      assert Util.camelize(:amount_in_kobo) == "amountInKobo"
      assert Util.camelize("customer_ref") == "customerRef"
      assert Util.camelize(:plan_ref) == "planRef"
      assert Util.camelize(:default_payment_method_id) == "defaultPaymentMethodId"
    end

    test "leaves single-word keys unchanged" do
      assert Util.camelize(:id) == "id"
      assert Util.camelize(:email) == "email"
      assert Util.camelize("status") == "status"
    end
  end

  describe "uuid4/0" do
    test "produces a canonical version-4 UUID" do
      uuid = Util.uuid4()
      assert uuid =~ ~r/\A[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\z/
    end

    test "is unique across calls" do
      uuids = for _ <- 1..1000, into: MapSet.new(), do: Util.uuid4()
      assert MapSet.size(uuids) == 1000
    end
  end

  describe "backoff_ms/1" do
    test "stays within the full-jitter ceiling (with default bounds)" do
      # Restore the real bounds for this assertion, then put them back.
      base = Application.get_env(:nombaone, :base_backoff_ms)
      cap = Application.get_env(:nombaone, :max_backoff_ms)
      Application.put_env(:nombaone, :base_backoff_ms, 500)
      Application.put_env(:nombaone, :max_backoff_ms, 8_000)

      try do
        for attempt <- 0..6 do
          ceiling = min(8_000, 500 * Integer.pow(2, attempt))
          delay = Util.backoff_ms(attempt)
          assert delay >= 0 and delay <= ceiling
        end
      after
        Application.put_env(:nombaone, :base_backoff_ms, base)
        Application.put_env(:nombaone, :max_backoff_ms, cap)
      end
    end
  end

  describe "retry_after_ms/1" do
    test "parses delta-seconds into milliseconds" do
      assert Util.retry_after_ms("2") == 2_000
      assert Util.retry_after_ms("0") == 0
      assert Util.retry_after_ms(" 5 ") == 5_000
    end

    test "returns nil when absent or unparseable" do
      assert Util.retry_after_ms(nil) == nil
      assert Util.retry_after_ms("soon") == nil
    end

    test "parses an HTTP-date into a non-negative delay" do
      # A date far in the future yields a positive delay; one in the past, zero.
      future = "Wed, 21 Oct 2099 07:28:00 GMT"
      assert Util.retry_after_ms(future) > 0

      past = "Wed, 21 Oct 2015 07:28:00 GMT"
      assert Util.retry_after_ms(past) == 0
    end
  end

  describe "merge_headers/1" do
    test "lowercases names and lets later layers win" do
      merged =
        Util.merge_headers([
          %{"Authorization" => "a", "Accept" => "json"},
          %{"authorization" => "b"}
        ])

      assert merged == %{"authorization" => "b", "accept" => "json"}
    end

    test "a nil value deletes a header" do
      merged = Util.merge_headers([%{"x-foo" => "1"}, %{"x-foo" => nil}])
      refute Map.has_key?(merged, "x-foo")
    end

    test "ignores nil layers and accepts atom keys" do
      merged = Util.merge_headers([nil, [{"x-a", "1"}], nil])
      assert merged == %{"x-a" => "1"}
    end
  end

  describe "encode_segment/1" do
    test "leaves ids untouched but escapes reserved characters" do
      assert Util.encode_segment("nbo123456789012cus") == "nbo123456789012cus"
      assert Util.encode_segment("a/b?c") == "a%2Fb%3Fc"
    end
  end
end
