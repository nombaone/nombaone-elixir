defmodule Nombaone.Invoices do
  @moduledoc """
  Invoices — read what the billing engine produced; void what should never be
  collected. You never create invoices — subscription cycles do.
  """

  use Nombaone.Resource

  alias Nombaone.Invoice

  @doc "Retrieve an invoice by id. Common errors: `404 INVOICE_NOT_FOUND`."
  @spec retrieve(Nombaone.Client.t(), String.t(), keyword()) ::
          {:ok, Invoice.t()} | {:error, Nombaone.Error.t()}
  def retrieve(client, id, opts \\ []) do
    API.request(
      client,
      %{method: :get, path: "/invoices/#{encode_segment(id)}", options: opts},
      Invoice
    )
  end

  @doc "Raising variant of `retrieve/3`."
  @spec retrieve!(Nombaone.Client.t(), String.t(), keyword()) :: Invoice.t()
  def retrieve!(client, id, opts \\ []), do: unwrap!(retrieve(client, id, opts))

  @doc """
  List invoices, newest first. Optional filters: `:customer_id`,
  `:subscription_id`, `:status`, `:limit`, `:cursor`.

  Note: the `:status` filter accepts `draft | open | paid | void |
  uncollectible` — **not** `partially_paid`, even though an invoice object can
  carry that status.

  ## Example

      for invoice <- Nombaone.Invoices.list!(client, %{status: "open"}) do
        IO.inspect({invoice.id, invoice.amount_due_in_kobo})
      end
  """
  @spec list(Nombaone.Client.t(), map(), keyword()) ::
          {:ok, Nombaone.Page.t()} | {:error, Nombaone.Error.t()}
  def list(client, params \\ %{}, opts \\ []) do
    API.list(client, %{method: :get, path: "/invoices", query: params, options: opts}, Invoice)
  end

  @doc "Raising variant of `list/3`."
  @spec list!(Nombaone.Client.t(), map(), keyword()) :: Nombaone.Page.t()
  def list!(client, params \\ %{}, opts \\ []), do: unwrap!(list(client, params, opts))

  @doc """
  Void an open, unpaid invoice. Paid invoices can't be voided — refund the
  settlement instead. Accepts an optional `:comment`.

  Common errors: `409 INVOICE_NOT_VOIDABLE`, `409 INVOICE_ALREADY_PAID`.
  """
  @spec void(Nombaone.Client.t(), String.t(), map(), keyword()) ::
          {:ok, Invoice.t()} | {:error, Nombaone.Error.t()}
  def void(client, id, params \\ %{}, opts \\ []) do
    API.request(
      client,
      %{method: :post, path: "/invoices/#{encode_segment(id)}/void", body: params, options: opts},
      Invoice
    )
  end

  @doc "Raising variant of `void/4`."
  @spec void!(Nombaone.Client.t(), String.t(), map(), keyword()) :: Invoice.t()
  def void!(client, id, params \\ %{}, opts \\ []), do: unwrap!(void(client, id, params, opts))
end
