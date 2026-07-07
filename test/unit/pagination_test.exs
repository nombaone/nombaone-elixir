defmodule Nombaone.PaginationTest do
  use ExUnit.Case, async: true

  alias Nombaone.{API, Page}
  alias Nombaone.Test.MockTransport

  # Three pages of two-ish items; the caster projects each item to its id so we
  # can prove it runs on every item across every page.
  defp three_pages do
    [
      MockTransport.json(
        200,
        MockTransport.envelope([%{"id" => "1"}, %{"id" => "2"}],
          pagination: %{"limit" => 2, "hasMore" => true, "nextCursor" => "cur_2"}
        )
      ),
      MockTransport.json(
        200,
        MockTransport.envelope([%{"id" => "3"}, %{"id" => "4"}],
          pagination: %{"limit" => 2, "hasMore" => true, "nextCursor" => "cur_3"}
        )
      ),
      MockTransport.json(
        200,
        MockTransport.envelope([%{"id" => "5"}],
          pagination: %{"limit" => 2, "hasMore" => false, "nextCursor" => nil}
        )
      )
    ]
  end

  defp list(outcomes, query \\ %{}) do
    pid = MockTransport.new(outcomes)
    client = Nombaone.new("nbo_sandbox_key", transport: MockTransport, transport_options: pid)
    caster = fn item -> item["id"] end
    {:ok, page} = API.list(client, %{method: :get, path: "/customers", query: query}, caster)
    {page, pid}
  end

  describe "a single page" do
    test "exposes cast data and pagination" do
      {page, _pid} = list(three_pages())
      assert page.data == ["1", "2"]

      assert page.pagination == %Nombaone.Pagination{
               limit: 2,
               has_more: true,
               next_cursor: "cur_2"
             }

      assert page.request_id == "req_test"
      assert Page.has_next_page?(page)
    end
  end

  describe "manual paging with next_page/1" do
    test "threads the cursor and preserves the original filters" do
      {page, pid} = list(three_pages(), %{status: "open"})
      assert {:ok, page2} = Page.next_page(page)
      assert page2.data == ["3", "4"]

      # The second request carried both the preserved filter and the next cursor.
      [_first, second | _] = MockTransport.requests(pid)
      assert second.url =~ "status=open"
      assert second.url =~ "cursor=cur_2"
    end

    test "raises on the terminal page" do
      # Walk to the last page, then confirm next_page/1 raises.
      {page, _pid} = list(three_pages())
      {:ok, page2} = Page.next_page(page)
      {:ok, page3} = Page.next_page(page2)

      refute Page.has_next_page?(page3)

      assert_raise ArgumentError, ~r/no next page/, fn -> Page.next_page(page3) end
    end

    test "propagates an API error from a page fetch as a tuple" do
      outcomes = [
        Enum.at(three_pages(), 0),
        MockTransport.json(
          500,
          MockTransport.error_envelope("SYSTEM_INTERNAL_ERROR", status: 500)
        )
      ]

      {page, _pid} = list(outcomes)
      # max_retries defaults to 2, but the error is terminal here after retries;
      # give the fetch no retry budget by exhausting a single 500 outcome.
      assert {:error, %Nombaone.ServerError{}} =
               Page.next_page(%{
                 page
                 | __spec__: Map.put(page.__spec__, :options, max_retries: 0)
               })
    end
  end

  describe "auto-iteration across all pages" do
    test "Enum walks every item, fetching pages lazily" do
      {page, pid} = list(three_pages())
      assert Enum.to_list(page) == ["1", "2", "3", "4", "5"]
      assert MockTransport.request_count(pid) == 3
    end

    test "a for-comprehension iterates the same way" do
      {page, _pid} = list(three_pages())
      assert for(id <- page, do: id) == ["1", "2", "3", "4", "5"]
    end

    test "Page.stream/1 is a lazy Stream — take/2 fetches no further pages" do
      {page, pid} = list([Enum.at(three_pages(), 0)])
      assert page |> Page.stream() |> Enum.take(1) == ["1"]
      # Only the initial page was fetched.
      assert MockTransport.request_count(pid) == 1
    end
  end

  describe "with_response on a list" do
    test "wraps the page in a Nombaone.Response" do
      pid = MockTransport.new(three_pages())
      client = Nombaone.new("nbo_sandbox_key", transport: MockTransport, transport_options: pid)

      assert {:ok, %Nombaone.Response{data: %Page{}, request_id: "req_test"}} =
               API.list(
                 client,
                 %{method: :get, path: "/customers", options: [with_response: true]},
                 nil
               )
    end
  end
end
