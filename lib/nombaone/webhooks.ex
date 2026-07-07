defmodule Nombaone.Webhooks do
  @moduledoc """
  Verify and parse incoming NombaOne webhook deliveries.

  This is pure crypto — **no API key or client needed**, only the endpoint's
  signing secret (shown once at create/rotate). Every function is a plain
  module function.

  > #### Feed it the raw body {: .warning}
  >
  > Decoding then re-encoding the JSON can reorder keys and change bytes, which
  > breaks the signature. Capture the body *before* any framework parses it. In
  > Phoenix, use a custom body reader that stashes the raw bytes (see the README),
  > or read `conn` before `Plug.Parsers`.

  ## Verify, then dedupe

      case Nombaone.Webhooks.construct_event(raw_body, signature_header, secret) do
        {:ok, event} ->
          unless already_processed?(event.event.id) do   # at-least-once ⇒ dedupe
            handle(event)
          end
          send_resp(conn, 200, "")

        {:error, %Nombaone.WebhookVerificationError{} = error} ->
          send_resp(conn, 400, Exception.message(error))
      end
  """

  alias Nombaone.{WebhookEvent, WebhookVerificationError}

  @default_tolerance_seconds 300

  @typedoc "Options for verification. `:tolerance` is max clock skew in seconds (default 300), or `:infinity` to skip the age check."
  @type verify_opts :: [tolerance: non_neg_integer() | :infinity]

  @doc """
  Verify a delivery's signature and timestamp, then parse and return the typed
  event. This is the one call your handler needs.

  Returns `{:ok, %Nombaone.WebhookEvent{}}`, or `{:error,
  %Nombaone.WebhookVerificationError{}}` on a missing/malformed header, a stale
  timestamp, an invalid signature, or a non-JSON body.

  `payload` may be a binary or iodata (the raw request body); `signature_header`
  is the `X-Nombaone-Signature` value; `secret` is the endpoint's signing secret.
  """
  @spec construct_event(iodata(), String.t() | nil, String.t() | nil, verify_opts()) ::
          {:ok, WebhookEvent.t()} | {:error, WebhookVerificationError.t()}
  def construct_event(payload, signature_header, secret, opts \\ []) do
    with :ok <- verify_signature(payload, signature_header, secret, opts) do
      parse_event(payload)
    end
  end

  @doc "Raising variant of `construct_event/4`."
  @spec construct_event!(iodata(), String.t() | nil, String.t() | nil, verify_opts()) ::
          WebhookEvent.t()
  def construct_event!(payload, signature_header, secret, opts \\ []) do
    case construct_event(payload, signature_header, secret, opts) do
      {:ok, event} -> event
      {:error, error} -> raise error
    end
  end

  @doc """
  Verify a delivery's signature and timestamp only (no parse). Returns `:ok`, or
  `{:error, %Nombaone.WebhookVerificationError{}}` with a distinct message per
  failure mode.
  """
  @spec verify_signature(iodata(), String.t() | nil, String.t() | nil, verify_opts()) ::
          :ok | {:error, WebhookVerificationError.t()}
  def verify_signature(_payload, header, _secret, _opts) when header in [nil, ""] do
    error("Missing X-Nombaone-Signature header — is this request really from NombaOne?")
  end

  def verify_signature(_payload, _header, secret, _opts) when secret in [nil, ""] do
    error("Missing signing secret — pass the secret shown when the endpoint was created.")
  end

  def verify_signature(payload, header, secret, opts) do
    raw = IO.iodata_to_binary(payload)

    with {:ok, timestamp, signatures} <- parse_header(header),
         :ok <- check_timestamp(timestamp, opts) do
      check_signatures(secret, timestamp, raw, signatures)
    end
  end

  @doc """
  Build a valid `X-Nombaone-Signature` header for a payload — to test your own
  handler without waiting on a real delivery. Options: `:timestamp` (unix
  seconds, defaults to now).

  ## Example

      payload = Jason.encode!(%{id: "nbo…whd", type: "invoice.paid", event: %{id: "nbo…evt", type: "invoice.paid", createdAt: "..."}, data: %{reference: "nbo…inv"}})
      header = Nombaone.Webhooks.generate_test_header(payload, "whsec_test")
      {:ok, event} = Nombaone.Webhooks.construct_event(payload, header, "whsec_test")
  """
  @spec generate_test_header(iodata(), String.t(), timestamp: integer()) :: String.t()
  def generate_test_header(payload, secret, opts \\ []) do
    timestamp = Keyword.get(opts, :timestamp, System.system_time(:second))
    raw = IO.iodata_to_binary(payload)
    "t=#{timestamp},v1=#{sign(secret, timestamp, raw)}"
  end

  # --- internals ---

  defp parse_header(header) do
    parsed =
      header
      |> String.split(",")
      |> Enum.reduce({nil, []}, fn pair, {timestamp, signatures} ->
        case String.split(pair, "=", parts: 2) do
          ["t", value] -> {String.trim(value), signatures}
          ["v1", value] -> {timestamp, add_signature(signatures, String.trim(value))}
          _ -> {timestamp, signatures}
        end
      end)

    case parsed do
      {timestamp, [_ | _] = signatures} when is_binary(timestamp) ->
        {:ok, timestamp, signatures}

      _ ->
        error(~s(Malformed X-Nombaone-Signature header — expected "t=<unix>,v1=<hex>".))
    end
  end

  defp add_signature(signatures, ""), do: signatures
  defp add_signature(signatures, value), do: signatures ++ [value]

  defp check_timestamp(timestamp_string, opts) do
    tolerance = Keyword.get(opts, :tolerance, @default_tolerance_seconds)

    case Integer.parse(timestamp_string) do
      {timestamp, ""} -> check_age(timestamp, tolerance)
      _ -> error("Malformed X-Nombaone-Signature header — `t` is not a unix timestamp.")
    end
  end

  defp check_age(_timestamp, :infinity), do: :ok

  defp check_age(timestamp, tolerance) do
    age = abs(System.system_time(:second) - timestamp)

    if age > tolerance do
      error(
        "Webhook timestamp is outside the allowed tolerance (#{age}s old, limit " <>
          "#{tolerance}s) — possible replay, or severe clock skew."
      )
    else
      :ok
    end
  end

  defp check_signatures(secret, timestamp, raw, signatures) do
    expected = sign(secret, timestamp, raw)

    if Enum.any?(signatures, &secure_equal?(&1, expected)) do
      :ok
    else
      error(
        "Webhook signature verification failed — check you are using this endpoint's " <>
          "current signing secret and the exact raw request body (no re-serialization)."
      )
    end
  end

  defp sign(secret, timestamp, raw) do
    :hmac
    |> :crypto.mac(:sha256, secret, "#{timestamp}.#{raw}")
    |> Base.encode16(case: :lower)
  end

  # Constant-time compare. `:crypto.hash_equals/2` raises on unequal lengths, so
  # guard length first (the length of a hex digest is not the secret).
  defp secure_equal?(a, b) do
    byte_size(a) == byte_size(b) and :crypto.hash_equals(a, b)
  end

  defp parse_event(payload) do
    raw = IO.iodata_to_binary(payload)

    case Jason.decode(raw) do
      {:ok, body} when is_map(body) -> {:ok, WebhookEvent.cast(ensure_event(body))}
      {:ok, _other} -> error("Webhook payload was not a JSON object.")
      {:error, _reason} -> error("Webhook payload was not valid JSON.")
    end
  end

  # Guarantee a dedupe-able `event.id` even if the delivery arrived flat (an
  # older shape with top-level id/type/createdAt and no nested `event`).
  defp ensure_event(body) do
    case Map.get(body, "event") do
      event when is_map(event) ->
        body

      _ ->
        Map.put(body, "event", %{
          "id" => string_or_empty(body["id"]),
          "type" => string_or_empty(body["type"]),
          "createdAt" => string_or_empty(body["createdAt"])
        })
    end
  end

  defp string_or_empty(value) when is_binary(value), do: value
  defp string_or_empty(_value), do: ""

  defp error(message), do: {:error, %WebhookVerificationError{message: message}}
end
