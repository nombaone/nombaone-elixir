# Pagination three ways: one page, manual cursor, and auto-iteration.
#
#   NOMBAONE_API_KEY=nbo_sandbox_… mix run examples/02_pagination.exs

client = Nombaone.new()

# Make sure there are a few customers to page through.
for _ <- 1..3 do
  Nombaone.Customers.create!(client, %{
    email: "page-#{System.unique_integer([:positive])}@example.com",
    name: "Pager"
  })
end

# One page.
{:ok, page} = Nombaone.Customers.list(client, %{limit: 2})
IO.puts("page 1: #{length(page.data)} customers, has_more=#{page.pagination.has_more}")

# Manual paging.
if Nombaone.Page.has_next_page?(page) do
  {:ok, next} = Nombaone.Page.next_page(page)
  IO.puts("page 2: #{length(next.data)} customers")
end

# Or let the SDK thread the cursors — walk the first 5 across pages.
IO.puts("\nfirst 5 across all pages:")

page
|> Nombaone.Page.stream()
|> Enum.take(5)
|> Enum.each(fn customer -> IO.puts("  #{customer.id}  #{customer.email}") end)
