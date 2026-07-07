defmodule Nombaone.WebhooksTest do
  use ExUnit.Case, async: true

  alias Nombaone.Webhooks

  # The canonical golden vector every NombaOne SDK must pass byte-for-byte.
  @secret "nbo_whsec_golden_0123456789abcdef0123456789abcdef"
  @golden_t 1_751_600_000
  @golden_payload ~s({"id":"nbo000000000001whd","type":"invoice.paid","event":{"id":"nbo000000000001evt","type":"invoice.paid","createdAt":"2026-07-04T10:00:00.000Z"},"data":{"reference":"nbo000000000001inv"}})
  @golden_header "t=1751600000,v1=ba56a072beccddbc014a3f72ef1b4a30e2008b61dcbcca4ae2f16c7e4427b374"

  describe "golden vector" do
    test "generate_test_header reproduces the golden header exactly" do
      assert Webhooks.generate_test_header(@golden_payload, @secret, timestamp: @golden_t) ==
               @golden_header
    end

    test "construct_event verifies and parses the golden delivery (tolerance: :infinity)" do
      assert {:ok, event} =
               Webhooks.construct_event(@golden_payload, @golden_header, @secret,
                 tolerance: :infinity
               )

      assert event.id == "nbo000000000001whd"
      assert event.type == "invoice.paid"
      assert event.event.id == "nbo000000000001evt"
      assert event.event.type == "invoice.paid"
      assert event.data == %{"reference" => "nbo000000000001inv"}
    end

    test "verify_signature alone returns :ok" do
      assert :ok =
               Webhooks.verify_signature(@golden_payload, @golden_header, @secret,
                 tolerance: :infinity
               )
    end
  end

  describe "rejection matrix" do
    test "a tampered payload is rejected" do
      tampered = String.replace(@golden_payload, "nbo000000000001inv", "nbo000000000009inv")

      assert {:error, %Nombaone.WebhookVerificationError{message: message}} =
               Webhooks.construct_event(tampered, @golden_header, @secret, tolerance: :infinity)

      assert message =~ "signature verification failed"
    end

    test "the wrong secret is rejected" do
      assert {:error, %Nombaone.WebhookVerificationError{}} =
               Webhooks.construct_event(@golden_payload, @golden_header, "nbo_whsec_wrong",
                 tolerance: :infinity
               )
    end

    test "a stale timestamp (older than tolerance) is rejected" do
      now = System.system_time(:second)
      header = Webhooks.generate_test_header(@golden_payload, @secret, timestamp: now - 301)

      assert {:error, %Nombaone.WebhookVerificationError{message: message}} =
               Webhooks.construct_event(@golden_payload, header, @secret)

      assert message =~ "outside the allowed tolerance"
    end

    test "a future timestamp is rejected symmetrically" do
      now = System.system_time(:second)
      header = Webhooks.generate_test_header(@golden_payload, @secret, timestamp: now + 301)

      assert {:error, %Nombaone.WebhookVerificationError{}} =
               Webhooks.construct_event(@golden_payload, header, @secret)
    end

    test "a timestamp within tolerance is accepted" do
      now = System.system_time(:second)
      header = Webhooks.generate_test_header(@golden_payload, @secret, timestamp: now - 299)
      assert {:ok, _event} = Webhooks.construct_event(@golden_payload, header, @secret)
    end

    test "multiple v1 pairs pass when any one matches (secret rotation)" do
      valid = @golden_header |> String.split("v1=") |> List.last()
      header = "t=#{@golden_t},v1=deadbeef,v1=#{valid}"

      assert {:ok, _event} =
               Webhooks.construct_event(@golden_payload, header, @secret, tolerance: :infinity)
    end

    test "a missing header gives a distinct message" do
      assert {:error, %{message: message}} =
               Webhooks.construct_event(@golden_payload, nil, @secret)

      assert message =~ "Missing X-Nombaone-Signature header"

      assert {:error, %{message: ^message}} =
               Webhooks.construct_event(@golden_payload, "", @secret)
    end

    test "a missing secret gives a distinct message" do
      assert {:error, %{message: message}} =
               Webhooks.construct_event(@golden_payload, @golden_header, nil)

      assert message =~ "Missing signing secret"
    end

    test "a malformed header is rejected" do
      assert {:error, %{message: message}} =
               Webhooks.construct_event(@golden_payload, "not-a-signature", @secret)

      assert message =~ "Malformed"
    end

    test "a non-JSON body with a valid signature is rejected at parse" do
      body = "not json"
      header = Webhooks.generate_test_header(body, @secret)

      assert {:error, %{message: message}} = Webhooks.construct_event(body, header, @secret)
      assert message =~ "not valid JSON"
    end
  end

  describe "construct_event!/4" do
    test "returns the event on success" do
      assert %Nombaone.WebhookEvent{type: "invoice.paid"} =
               Webhooks.construct_event!(@golden_payload, @golden_header, @secret,
                 tolerance: :infinity
               )
    end

    test "raises on failure" do
      assert_raise Nombaone.WebhookVerificationError, fn ->
        Webhooks.construct_event!(@golden_payload, "bad", @secret)
      end
    end
  end

  describe "legacy flat delivery shape" do
    test "synthesizes event from top-level fields so dedupe still works" do
      flat =
        ~s({"id":"nbo000000000001evt","type":"invoice.paid","createdAt":"2026-07-04T10:00:00.000Z","data":{"reference":"nbo000000000001inv"}})

      header = Webhooks.generate_test_header(flat, @secret)

      assert {:ok, event} = Webhooks.construct_event(flat, header, @secret)
      assert event.event.id == "nbo000000000001evt"
      assert event.event.type == "invoice.paid"
    end
  end

  describe "accepts iodata payloads" do
    test "works with a binary or an iolist" do
      iolist = [@golden_payload]

      assert {:ok, _} =
               Webhooks.construct_event(iolist, @golden_header, @secret, tolerance: :infinity)
    end
  end

  test "types/0 lists the 32 documented event types" do
    types = Nombaone.WebhookEvent.types()
    assert length(types) == 32
    assert "invoice.paid" in types
    assert "subscription.churned" in types
    refute "example.created" in types
  end
end
