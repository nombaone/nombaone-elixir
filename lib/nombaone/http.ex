defmodule Nombaone.HTTP do
  @moduledoc false

  # The request engine: build the request, run the retry loop, parse the
  # envelope, and return `{:ok, result}` or `{:error, error}`. This is the one
  # place the money-safety invariants live:
  #
  #   * The `Idempotency-Key` for a POST is computed ONCE, before the loop, so
  #     every automatic retry replays the same logical operation.
  #   * Only transport failures, timeouts, 408/429/5xx, and our own in-flight
  #     idempotency conflict are retried — never any other 4xx.

  alias Nombaone.{Client, Envelope, Error, Params, Util}

  @api_prefix "/v1"

  # Retried unconditionally (plus 409 IDEMPOTENCY_IN_PROGRESS). Mirrors the
  # reference SDK's fixed set rather than "all 5xx".
  @retryable_statuses MapSet.new([408, 429, 500, 502, 503, 504])

  @type spec :: %{
          required(:method) => Nombaone.Transport.method(),
          required(:path) => String.t(),
          optional(:query) => map() | nil,
          optional(:body) => map() | nil,
          optional(:options) => keyword()
        }

  @type result :: %{
          data: term(),
          pagination: map() | nil,
          request_id: String.t(),
          status: non_neg_integer(),
          headers: [{String.t(), String.t()}]
        }

  @doc "Run one logical API call end to end."
  @spec request(Client.t(), spec()) :: {:ok, result()} | {:error, Error.t()}
  def request(%Client{} = client, spec) do
    options = Map.get(spec, :options, [])
    timeout = Keyword.get(options, :timeout) || client.timeout
    max_retries = max(0, Keyword.get(options, :max_retries) || client.max_retries)

    url = client.base_url <> @api_prefix <> spec.path <> query_string(Map.get(spec, :query))
    {body, has_body?} = encode_body(Map.get(spec, :body))
    headers = build_headers(client, spec.method, has_body?, options)

    transport_request = %{
      method: spec.method,
      url: url,
      headers: Map.to_list(headers),
      body: body,
      timeout: timeout
    }

    run(client, transport_request, 0, max_retries)
  end

  defp run(client, request, attempt, max_retries) do
    case client.transport.request(request, client.transport_options) do
      {:ok, response} ->
        handle_response(client, request, response, attempt, max_retries)

      {:error, {kind, reason}} ->
        if attempt < max_retries do
          Process.sleep(Util.backoff_ms(attempt))
          run(client, request, attempt + 1, max_retries)
        else
          {:error, transport_error(kind, reason)}
        end
    end
  end

  defp handle_response(client, request, response, attempt, max_retries) do
    header_map = header_map(response.headers)
    parsed_body = decode_json(response.body)

    cond do
      response.status in 200..299 ->
        parse_success(parsed_body, response, header_map)

      attempt < max_retries and retryable?(response.status, parsed_body, header_map) ->
        delay = Util.retry_after_ms(header_map["retry-after"]) || Util.backoff_ms(attempt)
        Process.sleep(delay)
        run(client, request, attempt + 1, max_retries)

      true ->
        {:error, Error.from_response(response.status, parsed_body, header_map)}
    end
  end

  defp parse_success(parsed_body, response, header_map) do
    case Envelope.parse_success(parsed_body, header_map) do
      {:ok, parsed} ->
        {:ok,
         %{
           data: parsed.data,
           pagination: parsed.pagination,
           request_id: parsed.request_id,
           status: response.status,
           headers: response.headers
         }}

      :error ->
        {:error,
         %Nombaone.APIError{
           status: response.status,
           code: "SYSTEM_INTERNAL_ERROR",
           message: "Response was not a valid NombaOne envelope",
           request_id: header_map["x-request-id"]
         }}
    end
  end

  # Retry our own earlier in-flight attempt; replaying the same key resolves to
  # that attempt's result once it lands.
  defp retryable?(409, parsed_body, _headers) do
    code = get_in_map(parsed_body, ["error", "code"])
    code == "IDEMPOTENCY_IN_PROGRESS"
  end

  defp retryable?(status, _parsed_body, _headers), do: MapSet.member?(@retryable_statuses, status)

  defp transport_error(:timeout, reason) do
    %Nombaone.TimeoutError{
      message: "The request timed out. The SDK retried within its budget before giving up.",
      reason: reason
    }
  end

  defp transport_error(:connection, reason) do
    %Nombaone.ConnectionError{
      message: "The request failed to reach the NombaOne API (#{inspect(reason)}).",
      reason: reason
    }
  end

  defp build_headers(client, method, has_body?, options) do
    computed =
      %{
        "authorization" => "Bearer " <> client.api_key,
        "accept" => "application/json",
        "user-agent" => "nombaone-elixir/" <> Nombaone.version()
      }
      |> maybe_put("content-type", has_body? && "application/json")
      |> maybe_put("idempotency-key", method == :post && idempotency_key(options))

    Util.merge_headers([computed, client.default_headers, Keyword.get(options, :headers)])
  end

  # Computed ONCE, here, before the retry loop — the single most important line
  # in the SDK. Every automatic retry reuses this exact key.
  defp idempotency_key(options), do: Keyword.get(options, :idempotency_key) || Util.uuid4()

  defp maybe_put(map, _key, false), do: map
  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)

  defp encode_body(nil), do: {nil, false}
  defp encode_body(body) when is_map(body), do: {Jason.encode!(Params.encode_body(body)), true}

  defp query_string(query) do
    case Params.encode_query(query) do
      [] -> ""
      pairs -> "?" <> URI.encode_query(pairs)
    end
  end

  defp header_map(headers) do
    Map.new(headers, fn {name, value} -> {String.downcase(name), value} end)
  end

  defp decode_json(body) do
    case Jason.decode(body) do
      {:ok, decoded} -> decoded
      {:error, _reason} -> nil
    end
  end

  defp get_in_map(map, keys) when is_map(map), do: get_in_map_do(map, keys)
  defp get_in_map(_map, _keys), do: nil

  defp get_in_map_do(value, []), do: value

  defp get_in_map_do(map, [key | rest]) when is_map(map),
    do: get_in_map_do(Map.get(map, key), rest)

  defp get_in_map_do(_value, _keys), do: nil
end
