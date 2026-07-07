defmodule Nombaone.Util do
  @moduledoc false

  # Internal helpers shared across the transport, params, and hydration
  # layers. Nothing here is part of the public API.

  @max_backoff_ms 8_000
  @base_backoff_ms 500

  @doc """
  Convert a snake_case key (atom or binary) into its camelCase wire form.

      iex> Nombaone.Util.camelize(:amount_in_kobo)
      "amountInKobo"
      iex> Nombaone.Util.camelize("customer_ref")
      "customerRef"
      iex> Nombaone.Util.camelize(:id)
      "id"
  """
  @spec camelize(atom() | binary()) :: binary()
  def camelize(key) when is_atom(key), do: camelize(Atom.to_string(key))

  def camelize(key) when is_binary(key) do
    case String.split(key, "_") do
      [first] -> first
      [first | rest] -> IO.iodata_to_binary([first | Enum.map(rest, &upcase_first/1)])
    end
  end

  defp upcase_first(""), do: ""
  defp upcase_first(<<first::utf8, rest::binary>>), do: String.upcase(<<first::utf8>>) <> rest

  @doc """
  A fresh RFC 4122 version-4 UUID, sourced from `:crypto.strong_rand_bytes/1`.

  Used as the automatic `Idempotency-Key` for POSTs. Computed **once** per
  logical call, before the retry loop — never regenerated on a retry.
  """
  @spec uuid4() :: binary()
  def uuid4 do
    <<u0::48, _::4, u1::12, _::2, u2::62>> = :crypto.strong_rand_bytes(16)
    <<a::32, b::16, c::16, d::16, e::48>> = <<u0::48, 4::4, u1::12, 2::2, u2::62>>

    [a, b, c, d, e]
    |> Enum.zip([8, 4, 4, 4, 12])
    |> Enum.map_join("-", fn {value, width} ->
      value |> Integer.to_string(16) |> String.downcase() |> String.pad_leading(width, "0")
    end)
  end

  @doc """
  Full-jitter exponential backoff, in milliseconds: a random delay in
  `[0, min(8s, 500ms * 2^attempt))`. Jitter keeps a fleet of retrying clients
  from stampeding the API in lockstep.

  The base and cap can be tuned via `config :nombaone, base_backoff_ms:` /
  `max_backoff_ms:` — the test suite pins them to `0` for speed.
  """
  @spec backoff_ms(non_neg_integer()) :: non_neg_integer()
  def backoff_ms(attempt) when attempt >= 0 do
    base = Application.get_env(:nombaone, :base_backoff_ms, @base_backoff_ms)
    cap = Application.get_env(:nombaone, :max_backoff_ms, @max_backoff_ms)
    ceiling = min(cap, base * Integer.pow(2, attempt))
    trunc(:rand.uniform() * ceiling)
  end

  @doc """
  Parse a `Retry-After` header value into milliseconds. Accepts delta-seconds
  or an HTTP-date; returns `nil` when absent or unparseable so the caller falls
  back to its own backoff.
  """
  @spec retry_after_ms(binary() | nil) :: non_neg_integer() | nil
  def retry_after_ms(nil), do: nil

  def retry_after_ms(raw) when is_binary(raw) do
    trimmed = String.trim(raw)

    case Integer.parse(trimmed) do
      {seconds, ""} when seconds >= 0 -> seconds * 1_000
      _ -> retry_after_from_date(trimmed)
    end
  end

  defp retry_after_from_date(raw) do
    case :httpd_util.convert_request_date(String.to_charlist(raw)) do
      :bad_date ->
        nil

      datetime ->
        target = :calendar.datetime_to_gregorian_seconds(datetime)
        now = :calendar.datetime_to_gregorian_seconds(:calendar.universal_time())
        max(0, target - now) * 1_000
    end
  end

  @doc """
  Merge header layers left-to-right into a single map with lowercase string
  keys. Later layers win; a `nil` value deletes the header (letting a caller
  strip an SDK default for one request). Header names are case-insensitive, so
  everything is lowercased once here.
  """
  @spec merge_headers([%{optional(binary() | atom()) => binary() | nil} | nil]) :: %{
          optional(binary()) => binary()
        }
  def merge_headers(layers) do
    Enum.reduce(layers, %{}, &merge_layer/2)
  end

  defp merge_layer(nil, acc), do: acc
  defp merge_layer(layer, acc), do: Enum.reduce(layer, acc, &put_header/2)

  defp put_header({name, value}, acc) do
    key = name |> to_string() |> String.downcase()
    if is_nil(value), do: Map.delete(acc, key), else: Map.put(acc, key, to_string(value))
  end

  @doc """
  Percent-encode a single URL path segment. Ids come from user input — never
  interpolate them raw.

      iex> Nombaone.Util.encode_segment("nbo123456789012cus")
      "nbo123456789012cus"
      iex> Nombaone.Util.encode_segment("a/b?c")
      "a%2Fb%3Fc"
  """
  @spec encode_segment(binary()) :: binary()
  def encode_segment(value) when is_binary(value) do
    URI.encode(value, &URI.char_unreserved?/1)
  end
end
