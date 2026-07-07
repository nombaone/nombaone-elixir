# A webhook handler with verification, dedupe, and typed narrowing. The three
# rules are the same in Phoenix/Plug: raw body in, verify before parse, dedupe
# on event.event.id. This script needs no server, key, or network — it signs a
# delivery with the helper and runs the exact handler logic against it.
#
#   mix run examples/04_webhook_receiver.exs
#
# In Phoenix, capture the raw body with a custom body reader, then:
#
#     case Nombaone.Webhooks.construct_event(raw_body, signature_header, secret) do
#       {:ok, event} -> handle(event); send_resp(conn, 200, "")
#       {:error, error} -> send_resp(conn, 400, Exception.message(error))
#     end

secret = System.get_env("NOMBAONE_WEBHOOK_SECRET") || "nbo_whsec_demo_0123456789abcdef"

# The handler your endpoint would run. `seen` is an in-memory dedupe set here;
# use a persistent store (a DB unique index) in production.
handle = fn raw_body, signature_header, seen ->
  case Nombaone.Webhooks.construct_event(raw_body, signature_header, secret) do
    {:ok, event} ->
      if MapSet.member?(seen, event.event.id) do
        IO.puts("duplicate #{event.event.id} — skipped")
        {:duplicate, seen}
      else
        case event.type do
          "invoice.paid" -> IO.puts("unlock access for #{event.data["reference"]}")
          "invoice.payment_failed" -> IO.puts("payment failed (#{event.data["reason"]}) — dunning is on it")
          "invoice.action_required" -> IO.puts("send customer to #{event.data["checkoutLink"]}")
          other -> IO.puts("received #{other}")
        end

        {:ok, MapSet.put(seen, event.event.id)}
      end

    {:error, error} ->
      IO.puts("rejected delivery: #{Exception.message(error)}")
      {:rejected, seen}
  end
end

# Simulate a signed delivery (what NombaOne would POST to your endpoint).
payload =
  Jason.encode!(%{
    id: "nbo000000000001whd",
    type: "invoice.paid",
    event: %{id: "nbo000000000001evt", type: "invoice.paid", createdAt: "2026-07-06T10:00:00.000Z"},
    data: %{reference: "nbo000000000001inv"}
  })

header = Nombaone.Webhooks.generate_test_header(payload, secret)
seen = MapSet.new()

IO.puts("→ first delivery:")
{:ok, seen} = handle.(payload, header, seen)

IO.puts("\n→ same delivery redelivered (at-least-once):")
{:duplicate, seen} = handle.(payload, header, seen)

IO.puts("\n→ a tampered body:")
tampered = String.replace(payload, "nbo000000000001inv", "attacker-controlled")
{:rejected, _seen} = handle.(tampered, header, seen)
