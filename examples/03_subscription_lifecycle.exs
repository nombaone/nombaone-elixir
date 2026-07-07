# The subscription lifecycle: create → advance a cycle → preview next → cancel.
#
#   NOMBAONE_API_KEY=nbo_sandbox_… mix run examples/03_subscription_lifecycle.exs

client = Nombaone.new()
n = System.unique_integer([:positive])

{:ok, plan} = Nombaone.Plans.create(client, %{name: "Lifecycle #{n}"})
{:ok, price} = Nombaone.Plans.Prices.create(client, plan.id, %{unit_amount_in_kobo: 500_000, interval: "month"})
{:ok, customer} = Nombaone.Customers.create(client, %{email: "life-#{n}@example.com", name: "Life"})
{:ok, method} = Nombaone.Sandbox.create_payment_method(client, %{customer_id: customer.id, behavior: "success"})

{:ok, sub} =
  Nombaone.Subscriptions.create(client, %{customer_id: customer.id, price_id: price.id, payment_method_id: method.id})

IO.puts("created  #{sub.id} → #{sub.status}")

# The test clock: run the next billing cycle right now.
{:ok, advance} = Nombaone.Sandbox.advance_cycle(client, sub.id)
IO.puts("advanced outcome=#{advance.outcome}  invoice=#{advance.invoice.id} (₦#{div(advance.invoice.total_in_kobo, 100)})")

# Preview what the next cycle would bill.
{:ok, upcoming} = Nombaone.Subscriptions.retrieve_upcoming_invoice(client, sub.id)
IO.puts("upcoming amount_due=₦#{div(upcoming.amount_due_in_kobo, 100)}")

# Cancel at period end.
{:ok, canceled} = Nombaone.Subscriptions.cancel(client, sub.id, %{mode: "at_period_end"})
IO.puts("canceled #{canceled.id} → status=#{canceled.status} cancel_at_period_end=#{canceled.cancel_at_period_end}")
