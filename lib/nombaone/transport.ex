defmodule Nombaone.Transport do
  @moduledoc """
  The pluggable HTTP back-end.

  The SDK owns the retry, idempotency, and envelope logic; a transport only
  performs one HTTP round-trip. The default is `Nombaone.Transport.HTTPC`
  (Erlang's `:httpc`, zero extra dependencies). Swap in your own — a Finch or
  Req adapter, or a recording double for tests — by implementing this behaviour
  and passing it to `Nombaone.new/2`:

      Nombaone.new(key, transport: MyTransport, transport_options: opts)

  Your `c:request/2` receives the fully-built request (absolute URL, all
  headers, encoded body, per-attempt timeout) and the `transport_options` term
  from the client. Return `{:ok, response}` for any completed HTTP exchange
  (including 4xx/5xx — the engine interprets the status), or `{:error, failure}`
  when the request never completed.
  """

  @typedoc "The HTTP method, lowercased."
  @type method :: :get | :post | :patch | :put | :delete

  @typedoc "A fully-built request. `body` is `nil` for methods without one."
  @type request :: %{
          method: method(),
          url: String.t(),
          headers: [{String.t(), String.t()}],
          body: iodata() | nil,
          timeout: non_neg_integer()
        }

  @typedoc "A completed HTTP response. `status` may be any code, including 4xx/5xx."
  @type response :: %{
          status: non_neg_integer(),
          headers: [{String.t(), String.t()}],
          body: binary()
        }

  @typedoc """
  A request that never completed. `:timeout` means the attempt exceeded its
  budget (retryable); `:connection` is any other transport failure (retryable).
  """
  @type failure :: {:timeout, term()} | {:connection, term()}

  @doc "Perform one HTTP round-trip."
  @callback request(request(), transport_options :: term()) ::
              {:ok, response()} | {:error, failure()}
end
