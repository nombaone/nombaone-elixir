defmodule Nombaone.Error do
  @moduledoc """
  Errors are a feature.

  Every failed call resolves to `{:error, error}` (or raises, from a `!`
  variant), where `error` is one of the structs in this family. Each API error
  carries everything the wire said: the stable machine `code` to branch on, a
  human `hint` telling you exactly what to do next, a `doc_url` deep-linking
  into the error reference, per-field details on validation failures, and the
  `request_id` to quote to support.

  ## Branch on the code, or match the struct

  The `code` is stable across API versions — branch on it:

      case Nombaone.Subscriptions.create(client, params) do
        {:ok, subscription} -> subscription
        {:error, %{code: "SUBSCRIPTION_PAYMENT_METHOD_REQUIRED"}} -> attach_a_card()
        {:error, error} -> Logger.error(Exception.message(error))
      end

  Or match the struct module, keyed by HTTP status class:

  | Status | Struct                             |
  | ------ | ---------------------------------- |
  | 400    | `Nombaone.BadRequestError`         |
  | 401    | `Nombaone.AuthenticationError`     |
  | 403    | `Nombaone.PermissionDeniedError`   |
  | 404    | `Nombaone.NotFoundError`           |
  | 409    | `Nombaone.ConflictError`           |
  | 422    | `Nombaone.ValidationError`         |
  | 429    | `Nombaone.RateLimitError`          |
  | 5xx    | `Nombaone.ServerError`             |
  | other  | `Nombaone.APIError`                |

  Plus the transport-level `Nombaone.ConnectionError` / `Nombaone.TimeoutError`,
  and `Nombaone.WebhookVerificationError` from the webhooks helper.

  Every error struct is also an Elixir exception, so `Exception.message/1`
  renders the message with the hint appended, and `!` methods can `raise` it.
  """

  # Vendored from the platform's `PUBLIC_ERROR_CODES` (packages/errors/src/codes.ts).
  # The union is OPEN — an unknown future code still parses; this list only powers
  # constants and documentation, it never gates parsing.
  @public_error_codes ~w(
    CLIENT_INVALID_REQUEST
    CLIENT_VALIDATION_FAILED
    CLIENT_FORBIDDEN
    CLIENT_ROUTE_NOT_FOUND
    CLIENT_RESOURCE_NOT_FOUND
    CLIENT_CONFLICT
    INVALID_CURSOR
    API_KEY_MISSING
    API_KEY_INVALID
    API_KEY_SCOPE_FORBIDDEN
    API_KEY_ENVIRONMENT_MISMATCH
    API_KEY_HOST_MISMATCH
    IDEMPOTENCY_KEY_MISSING
    IDEMPOTENCY_KEY_REUSED
    IDEMPOTENCY_IN_PROGRESS
    RATE_LIMIT_EXCEEDED
    PLATFORM_MAINTENANCE
    WEBHOOK_SIGNATURE_INVALID
    CUSTOMER_NOT_FOUND
    CUSTOMER_EMAIL_TAKEN
    PLAN_NOT_FOUND
    PLAN_NAME_TAKEN
    PLAN_ALREADY_ARCHIVED
    PLAN_HAS_ACTIVE_SUBSCRIBERS
    PRICE_NOT_FOUND
    PRICE_PLAN_MISMATCH
    PRICE_ALREADY_INACTIVE
    PRICE_TIERED_NOT_SUPPORTED
    PAYMENT_METHOD_NOT_FOUND
    PAYMENT_METHOD_NOT_ACTIVE
    PAYMENT_METHOD_KIND_MISMATCH
    MANDATE_NOT_ACTIVE
    MANDATE_MAX_AMOUNT_EXCEEDED
    MANDATE_CONSENT_PENDING
    SUBSCRIPTION_NOT_FOUND
    SUBSCRIPTION_ILLEGAL_TRANSITION
    SUBSCRIPTION_VERSION_CONFLICT
    SUBSCRIPTION_NOT_TERMINAL
    SUBSCRIPTION_PAYMENT_METHOD_REQUIRED
    INVOICE_NOT_FOUND
    INVOICE_ALREADY_FINALIZED
    INVOICE_ALREADY_PAID
    INVOICE_NOT_VOIDABLE
    SUBSCRIPTION_SCHEDULE_NOT_FOUND
    SUBSCRIPTION_SCHEDULE_CONFLICT
    SUBSCRIPTION_SCHEDULE_INVALID_EFFECTIVE_AT
    PRORATION_NOT_APPLICABLE
    PRORATION_INTERVAL_SWITCH_UNSUPPORTED
    COUPON_NOT_FOUND
    COUPON_EXPIRED
    COUPON_MAX_REDEMPTIONS_REACHED
    COUPON_INVALID_DEFINITION
    COUPON_ALREADY_APPLIED
    DISCOUNT_NOT_FOUND
    CREDIT_GRANT_NOT_FOUND
    CREDIT_GRANT_ALREADY_VOIDED
    CREDIT_INSUFFICIENT_BALANCE
    CREDIT_INVALID_AMOUNT
    DUNNING_NO_OPEN_INVOICE
    DUNNING_ATTEMPT_NOT_FOUND
    DUNNING_CARD_UPDATE_REQUIRED
    DUNNING_ALREADY_TERMINAL
    SETTLEMENT_NOT_FOUND
    SETTLEMENT_SUBACCOUNT_NOT_FOUND
    REFUND_ALREADY_REFUNDED
    REFUND_AMOUNT_EXCEEDS_NET
    ESCROW_LOCKED
    PAYOUT_EXCEEDS_AVAILABLE
    QUOTA_EXCEEDED
    EXAMPLE_NOT_FOUND
    SYSTEM_INTERNAL_ERROR
    SYSTEM_UPSTREAM_ERROR
  )

  @typedoc """
  A machine-readable error code. Modeled as a plain string and kept **open** —
  a code the API adds tomorrow still parses today. See `public_error_codes/0`
  for the known set.
  """
  @type code :: String.t()

  @typedoc "Any error this SDK returns or raises."
  @type t ::
          Nombaone.APIError.t()
          | Nombaone.BadRequestError.t()
          | Nombaone.AuthenticationError.t()
          | Nombaone.PermissionDeniedError.t()
          | Nombaone.NotFoundError.t()
          | Nombaone.ConflictError.t()
          | Nombaone.ValidationError.t()
          | Nombaone.RateLimitError.t()
          | Nombaone.ServerError.t()
          | Nombaone.ConnectionError.t()
          | Nombaone.TimeoutError.t()
          | Nombaone.WebhookVerificationError.t()

  @doc """
  The known set of public error codes, vendored from the platform. The wire may
  still emit a code outside this list — the SDK passes it through unchanged.
  """
  @spec public_error_codes() :: [String.t()]
  def public_error_codes, do: @public_error_codes

  @doc false
  # Shared machinery for the API-error structs. Each `use`s this to get the
  # common field set, the `t` type, and a hint-appending `message/1`.
  defmacro __using__(opts) do
    extra = Keyword.get(opts, :extra, [])

    quote do
      defexception [
                     :status,
                     :code,
                     :message,
                     :hint,
                     :doc_url,
                     :fields,
                     :request_id
                   ] ++ unquote(extra)

      @type t :: %__MODULE__{
              status: non_neg_integer() | nil,
              code: Nombaone.Error.code() | nil,
              message: String.t() | nil,
              hint: String.t() | nil,
              doc_url: String.t() | nil,
              fields: %{optional(String.t()) => [String.t()]} | nil,
              request_id: String.t() | nil
            }

      @impl Exception
      def message(%__MODULE__{message: message, hint: hint}),
        do: Nombaone.Error.render_message(message, hint)

      defoverridable message: 1
    end
  end

  @doc false
  # Surface the hint in the rendered message itself — the fix arrives with the
  # failure, no docs tab required.
  @spec render_message(String.t() | nil, String.t() | nil) :: String.t()
  def render_message(message, hint) when hint in [nil, ""], do: message || "NombaOne API error"
  def render_message(message, hint), do: "#{message} — #{hint}"

  @doc """
  Build the right error struct from a non-2xx response: the parsed body (a map
  or `nil` for a non-JSON body) and a header lookup map with lowercase keys.
  """
  @spec from_response(non_neg_integer(), map() | nil, %{optional(String.t()) => String.t()}) ::
          t()
  def from_response(status, body, headers) do
    parsed = parse_error_body(body)
    code = parsed.code || default_code_for_status(status)
    message = parsed.message || "Request failed with status #{status}"
    request_id = parsed.request_id || headers["x-request-id"]

    base = %{
      status: status,
      code: code,
      message: message,
      hint: parsed.hint,
      doc_url: parsed.doc_url,
      fields: parsed.fields,
      request_id: request_id
    }

    build(status, base, headers)
  end

  @doc """
  The fallback code for an HTTP status when the body carries none (a proxy
  error page, say). Never crashes the parser.
  """
  @spec default_code_for_status(non_neg_integer()) :: String.t()
  def default_code_for_status(400), do: "CLIENT_INVALID_REQUEST"
  def default_code_for_status(401), do: "API_KEY_INVALID"
  def default_code_for_status(403), do: "CLIENT_FORBIDDEN"
  def default_code_for_status(404), do: "CLIENT_RESOURCE_NOT_FOUND"
  def default_code_for_status(409), do: "CLIENT_CONFLICT"
  def default_code_for_status(422), do: "CLIENT_VALIDATION_FAILED"
  def default_code_for_status(429), do: "RATE_LIMIT_EXCEEDED"
  def default_code_for_status(status) when status in [502, 503, 504], do: "SYSTEM_UPSTREAM_ERROR"
  def default_code_for_status(_status), do: "SYSTEM_INTERNAL_ERROR"

  defp build(400, base, _headers), do: struct(Nombaone.BadRequestError, base)
  defp build(401, base, _headers), do: struct(Nombaone.AuthenticationError, base)
  defp build(403, base, _headers), do: struct(Nombaone.PermissionDeniedError, base)
  defp build(404, base, _headers), do: struct(Nombaone.NotFoundError, base)
  defp build(409, base, _headers), do: struct(Nombaone.ConflictError, base)
  defp build(422, base, _headers), do: struct(Nombaone.ValidationError, base)

  defp build(429, base, headers) do
    struct(
      Nombaone.RateLimitError,
      Map.merge(base, %{
        retry_after: parse_int(headers["retry-after"]),
        limit: parse_int(headers["x-ratelimit-limit"]),
        remaining: parse_int(headers["x-ratelimit-remaining"])
      })
    )
  end

  defp build(status, base, _headers) when status >= 500, do: struct(Nombaone.ServerError, base)
  defp build(_status, base, _headers), do: struct(Nombaone.APIError, base)

  defp parse_error_body(body) when is_map(body) do
    error =
      case Map.get(body, "error") do
        map when is_map(map) -> map
        _ -> %{}
      end

    meta = Map.get(body, "meta")
    request_id = if is_map(meta), do: Map.get(meta, "requestId"), else: nil

    %{
      code: string_or_nil(error["code"]),
      message: string_or_nil(error["message"]),
      hint: string_or_nil(error["hint"]),
      doc_url: string_or_nil(error["docUrl"]),
      fields: fields_or_nil(error["fields"]),
      request_id: string_or_nil(request_id)
    }
  end

  defp parse_error_body(_body),
    do: %{code: nil, message: nil, hint: nil, doc_url: nil, fields: nil, request_id: nil}

  defp string_or_nil(value) when is_binary(value), do: value
  defp string_or_nil(_value), do: nil

  defp fields_or_nil(value) when is_map(value), do: value
  defp fields_or_nil(_value), do: nil

  defp parse_int(value) when is_binary(value) do
    case Integer.parse(value) do
      {int, _rest} -> int
      :error -> nil
    end
  end

  defp parse_int(_value), do: nil
end

defmodule Nombaone.APIError do
  @moduledoc "A non-2xx response with a status the SDK has no more-specific struct for."
  use Nombaone.Error
end

defmodule Nombaone.BadRequestError do
  @moduledoc "400 — the request could not be understood."
  use Nombaone.Error
end

defmodule Nombaone.AuthenticationError do
  @moduledoc "401 — a missing, invalid, revoked, or wrong-environment API key."
  use Nombaone.Error
end

defmodule Nombaone.PermissionDeniedError do
  @moduledoc "403 — a valid key, but not allowed (missing scope, foreign resource)."
  use Nombaone.Error
end

defmodule Nombaone.NotFoundError do
  @moduledoc "404 — no resource at that id in this environment."
  use Nombaone.Error
end

defmodule Nombaone.ConflictError do
  @moduledoc "409 — conflicts with current state (including idempotency reuse/in-progress)."
  use Nombaone.Error
end

defmodule Nombaone.ValidationError do
  @moduledoc """
  422 — one or more fields are invalid. See `fields` for the per-field
  messages (a map of field path → list of messages).
  """
  use Nombaone.Error
end

defmodule Nombaone.RateLimitError do
  @moduledoc """
  429 — slow down. `retry_after` is the seconds until the window rolls over
  (the SDK already honored it on automatic retries); `limit`/`remaining` mirror
  the `X-RateLimit-*` headers.
  """
  use Nombaone.Error, extra: [:retry_after, :limit, :remaining]
end

defmodule Nombaone.ServerError do
  @moduledoc "5xx — something failed on NombaOne's side. Safe to retry (the SDK already did)."
  use Nombaone.Error
end

defmodule Nombaone.ConnectionError do
  @moduledoc """
  The request never completed — DNS failure, connection reset, or TLS error.
  `reason` carries the underlying transport term.
  """
  defexception [:message, :reason]

  @type t :: %__MODULE__{message: String.t() | nil, reason: term()}

  @impl Exception
  def message(%__MODULE__{message: message}), do: message || "Connection error"
end

defmodule Nombaone.TimeoutError do
  @moduledoc "A single attempt exceeded its timeout budget. Retried automatically."
  defexception [:message, :reason]

  @type t :: %__MODULE__{message: String.t() | nil, reason: term()}

  @impl Exception
  def message(%__MODULE__{message: message}), do: message || "Request timed out"
end

defmodule Nombaone.WebhookVerificationError do
  @moduledoc "Webhook signature or timestamp verification failed. Reject the delivery."
  defexception [:message]

  @type t :: %__MODULE__{message: String.t() | nil}

  @impl Exception
  def message(%__MODULE__{message: message}), do: message || "Webhook verification failed"
end
