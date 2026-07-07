# Quickstart: from a sandbox key to a live subscription in a handful of calls.
#
#   NOMBAONE_API_KEY=nbo_sandbox_… mix run examples/01_quickstart.exs

client = Nombaone.new()
IO.puts("Talking to #{client.base_url} in #{client.mode} mode\n")

{:ok, plan} = Nombaone.Plans.create(client, %{name: "Pro #{System.unique_integer([:positive])}"})
IO.puts("plan     #{plan.id}")

{:ok, price} =
  Nombaone.Plans.Prices.create(client, plan.id, %{
    unit_amount_in_kobo: 250_000,
    interval: "month"
  })

IO.puts("price    #{price.id}  (₦#{div(price.unit_amount_in_kobo, 100)}/#{price.interval})")

{:ok, customer} =
  Nombaone.Customers.create(client, %{email: "ada-#{System.unique_integer([:positive])}@example.com", name: "Ada Lovelace"})

IO.puts("customer #{customer.id}  (#{customer.email})")

# Sandbox: mint a deterministic test card, then subscribe.
{:ok, method} = Nombaone.Sandbox.create_payment_method(client, %{customer_id: customer.id, behavior: "success"})
IO.puts("method   #{method.id}  (#{method.kind})")

{:ok, subscription} =
  Nombaone.Subscriptions.create(client, %{
    customer_id: customer.id,
    price_id: price.id,
    payment_method_id: method.id
  })

IO.puts("\nsubscription #{subscription.id} → #{String.upcase(subscription.status)} 🎉")
