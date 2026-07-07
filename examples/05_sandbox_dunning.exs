# Watch the core loop — bill, fail, recover — without waiting a month: mint a
# thin-balance card, subscribe on a short trial, and force the cycle with the
# sandbox test clock so the decline happens where it does in real life.
#
#   NOMBAONE_API_KEY=nbo_sandbox_… mix run examples/05_sandbox_dunning.exs

client = Nombaone.new()
n = System.unique_integer([:positive])

{:ok, plan} = Nombaone.Plans.create(client, %{name: "Dunning #{n}"})
{:ok, price} = Nombaone.Plans.Prices.create(client, plan.id, %{unit_amount_in_kobo: 500_000, interval: "month"})
{:ok, customer} = Nombaone.Customers.create(client, %{email: "dunning-#{n}@example.com", name: "Dunning Demo"})

# A card that declines like a thin balance does: "not yet", not "no".
{:ok, method} =
  Nombaone.Sandbox.create_payment_method(client, %{customer_id: customer.id, behavior: "decline_insufficient_funds"})

# Start on a short trial so creation itself charges nothing — the decline
# happens at the first billing cycle, not at create time.
{:ok, subscription} =
  Nombaone.Subscriptions.create(client, %{
    customer_id: customer.id,
    price_id: price.id,
    payment_method_id: method.id,
    trial_days: 7
  })

IO.puts("subscribed: #{subscription.status}")

# Force the next billing cycle through the real engine — invoice, charge
# attempt, ledger, dunning.
{:ok, cycle} = Nombaone.Sandbox.advance_cycle(client, subscription.id)
IO.puts("cycle outcome: #{cycle.outcome}")
IO.puts("invoice #{cycle.invoice.id}: ₦#{div(cycle.invoice.total_in_kobo, 100)} → #{cycle.invoice.status}")

# See what recovery is doing about it. `past_due` is not canceled — honor the
# grace window before cutting anyone off.
{:ok, dunning} = Nombaone.Subscriptions.Dunning.retrieve(client, subscription.id)
IO.puts("dunning: #{dunning.status}, attempts #{dunning.attempts_used}/#{dunning.max_attempts}")
if dunning.next_attempt_at, do: IO.puts("next retry at #{dunning.next_attempt_at}")
if dunning.grace_access_until, do: IO.puts("grace access until #{dunning.grace_access_until}")
