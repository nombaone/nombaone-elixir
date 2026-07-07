defmodule Nombaone.Params do
  @moduledoc false

  # Turns idiomatic snake_case Elixir maps into the exact camelCase JSON the
  # wire expects. The one law: keys are camelized (recursively), but the
  # *values* of `metadata`/`payload` pass through byte-for-byte — those are
  # free-form user JSON and must never be rewritten.

  alias Nombaone.Util

  # Keys whose values are opaque, user-owned JSON — never transform them.
  @passthrough_keys ~w(metadata payload)

  @doc """
  Encode a request body map for the wire: camelize every key, recursing into
  nested maps and lists, but leave `metadata`/`payload` values untouched.

  `nil` values are preserved — the caller only includes keys it means to send,
  and an explicit `nil` is how a nullable field is cleared (e.g. `phone: nil`).
  """
  @spec encode_body(map()) :: map()
  def encode_body(map) when is_map(map), do: deep_camelize(map)

  @doc """
  Encode a query-filter map: camelize keys and drop `nil` values (an omitted
  filter, not an empty one). Values are stringified.
  """
  @spec encode_query(map() | nil) :: [{binary(), binary()}]
  def encode_query(nil), do: []

  def encode_query(map) when is_map(map) do
    map
    |> Enum.reject(fn {_key, value} -> is_nil(value) end)
    |> Enum.map(fn {key, value} -> {Util.camelize(key), to_string(value)} end)
  end

  defp deep_camelize(map) when is_map(map) and not is_struct(map) do
    Map.new(map, fn {key, value} ->
      camel_key = Util.camelize(key)

      camel_value =
        if to_string(key) in @passthrough_keys do
          value
        else
          deep_camelize_value(value)
        end

      {camel_key, camel_value}
    end)
  end

  defp deep_camelize_value(value) when is_map(value) and not is_struct(value),
    do: deep_camelize(value)

  defp deep_camelize_value(value) when is_list(value), do: Enum.map(value, &deep_camelize_value/1)
  defp deep_camelize_value(value), do: value
end
