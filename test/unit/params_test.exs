defmodule Nombaone.ParamsTest do
  use ExUnit.Case, async: true

  alias Nombaone.Params

  describe "encode_body/1" do
    test "camelizes top-level keys" do
      assert Params.encode_body(%{amount_in_kobo: 250_000, source: "manual"}) ==
               %{"amountInKobo" => 250_000, "source" => "manual"}
    end

    test "recurses into nested maps and lists of maps" do
      encoded =
        Params.encode_body(%{
          collection_method: "charge_automatically",
          line_items: [%{price_id: "nbo…prc", unit_amount_in_kobo: 100}]
        })

      assert encoded == %{
               "collectionMethod" => "charge_automatically",
               "lineItems" => [%{"priceId" => "nbo…prc", "unitAmountInKobo" => 100}]
             }
    end

    test "preserves metadata values byte-for-byte (never rewrites the keys)" do
      encoded =
        Params.encode_body(%{customer_id: "c", metadata: %{:crm_id => "x", "snake_key" => 1}})

      assert encoded == %{
               "customerId" => "c",
               "metadata" => %{:crm_id => "x", "snake_key" => 1}
             }
    end

    test "preserves payload values byte-for-byte" do
      encoded = Params.encode_body(%{type: "invoice.paid", payload: %{some_key: "keep_me"}})
      assert encoded == %{"type" => "invoice.paid", "payload" => %{some_key: "keep_me"}}
    end

    test "keeps explicit nil values (nullable-to-clear semantics)" do
      assert Params.encode_body(%{phone: nil}) == %{"phone" => nil}
    end
  end

  describe "encode_query/1" do
    test "camelizes keys and stringifies values, dropping nils" do
      result = Params.encode_query(%{customer_id: "c", status: :open, limit: 50, cursor: nil})

      assert Enum.sort(result) ==
               Enum.sort([{"customerId", "c"}, {"status", "open"}, {"limit", "50"}])
    end

    test "returns an empty list for nil or empty input" do
      assert Params.encode_query(nil) == []
      assert Params.encode_query(%{}) == []
    end
  end
end
