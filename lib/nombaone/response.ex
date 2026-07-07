defmodule Nombaone.Response do
  @moduledoc """
  The full result of a call, returned when you pass `with_response: true` as a
  per-call option. `data` is exactly what you would otherwise receive; the rest
  is transport metadata — the `request_id` to quote to support, the HTTP
  `status`, and the raw response `headers` (rate-limit info and friends).

      {:ok, %Nombaone.Response{data: customer, request_id: id}} =
        Nombaone.Customers.retrieve(client, customer_id, with_response: true)
  """

  @enforce_keys [:data, :status, :request_id, :headers]
  defstruct [:data, :status, :request_id, :headers]

  @type t :: %__MODULE__{
          data: term(),
          status: non_neg_integer(),
          request_id: String.t(),
          headers: [{String.t(), String.t()}]
        }
end
