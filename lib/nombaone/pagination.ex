defmodule Nombaone.Pagination do
  @moduledoc """
  Cursor-pagination metadata, returned at the top level of every list response.

  Pagination is cursor-only and forward-only — there are no total counts. Use
  `next_cursor` to fetch the next page (or let `Nombaone.Page` do it for you).
  """

  @enforce_keys [:limit, :has_more, :next_cursor]
  defstruct [:limit, :has_more, :next_cursor]

  @type t :: %__MODULE__{
          limit: non_neg_integer(),
          has_more: boolean(),
          next_cursor: String.t() | nil
        }
end
