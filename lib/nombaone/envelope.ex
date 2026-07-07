defmodule Nombaone.Envelope do
  @moduledoc false

  # Minimal structural checks on the success envelope. The transport trusts the
  # API's contract (`{success, data, meta.requestId}`), but a proxy or middlebox
  # can hand back arbitrary JSON — these guards turn that into a clean error
  # instead of a crash on a deep read.

  @type parsed :: %{
          data: term(),
          pagination:
            %{limit: integer(), has_more: boolean(), next_cursor: String.t() | nil} | nil,
          request_id: String.t()
        }

  @doc """
  Parse a decoded success body. Returns `{:ok, parsed}` when it looks like a
  NombaOne envelope (`success: true` with a `data` key), or `:error` otherwise.
  """
  @spec parse_success(term(), %{optional(String.t()) => String.t()}) :: {:ok, parsed()} | :error
  def parse_success(body, headers) when is_map(body) do
    if Map.get(body, "success") == true and Map.has_key?(body, "data") do
      {:ok,
       %{
         data: Map.get(body, "data"),
         pagination: parse_pagination(Map.get(body, "pagination")),
         request_id: request_id(body, headers)
       }}
    else
      :error
    end
  end

  def parse_success(_body, _headers), do: :error

  defp parse_pagination(%{"hasMore" => has_more} = pagination) when is_boolean(has_more) do
    %{
      limit: if(is_integer(pagination["limit"]), do: pagination["limit"], else: 0),
      has_more: has_more,
      next_cursor:
        if(is_binary(pagination["nextCursor"]), do: pagination["nextCursor"], else: nil)
    }
  end

  defp parse_pagination(_pagination), do: nil

  defp request_id(body, headers) do
    meta = Map.get(body, "meta")
    request_id = if is_map(meta), do: Map.get(meta, "requestId"), else: nil

    if is_binary(request_id), do: request_id, else: Map.get(headers, "x-request-id", "")
  end
end
