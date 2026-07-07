defmodule Nombaone.Client do
  @moduledoc """
  The API client — configuration plus the HTTP engine's context.

  Build one with `Nombaone.new/2` (a thin delegate to `new/2` here) and thread
  it as the first argument to every resource call. The struct is plain data and
  safe to share across processes.

  ## Options

    * `:api_key` — your secret key (`nbo_sandbox_…` / `nbo_live_…`). Defaults to
      the `NOMBAONE_API_KEY` environment variable. Server-side only.
    * `:base_url` — override the API origin (no `/v1`). Defaults to the host
      matching the key's environment. Required if the key prefix is unknown.
    * `:timeout` — per-attempt timeout in **milliseconds**. Default `30_000`.
    * `:max_retries` — automatic retry budget. Default `2` (3 attempts total).
    * `:transport` — a `Nombaone.Transport` module. Default
      `Nombaone.Transport.HTTPC`.
    * `:transport_options` — an opaque term passed to the transport.
    * `:default_headers` — a map of headers added to every request.

  The read-only `:mode` and `:base_url` fields are derived at construction.
  """

  @base_urls %{
    sandbox: "https://sandbox.api.nombaone.xyz",
    live: "https://api.nombaone.xyz"
  }

  @default_timeout 30_000
  @default_max_retries 2

  @enforce_keys [:api_key, :base_url, :mode, :timeout, :max_retries, :transport]
  defstruct [
    :api_key,
    :base_url,
    :mode,
    :timeout,
    :max_retries,
    :transport,
    :transport_options,
    default_headers: %{}
  ]

  @typedoc "The environment the key (and everything created with it) lives in."
  @type mode :: :sandbox | :live

  @type t :: %__MODULE__{
          api_key: String.t(),
          base_url: String.t(),
          mode: mode(),
          timeout: non_neg_integer(),
          max_retries: non_neg_integer(),
          transport: module(),
          transport_options: term(),
          default_headers: map()
        }

  @doc "The built-in host for each environment."
  @spec base_urls() :: %{mode() => String.t()}
  def base_urls, do: @base_urls

  @doc """
  Build a client. See the module doc for options. Raises `ArgumentError` on a
  missing or unrecognized key (a configuration mistake should fail loudly, at
  construction — not on the first request).
  """
  @spec new(String.t() | keyword(), keyword()) :: t()
  def new(api_key_or_options \\ [], options \\ [])

  def new(api_key, options) when is_binary(api_key) and is_list(options),
    do: build(Keyword.put(options, :api_key, api_key))

  def new(options, more_options) when is_list(options) and is_list(more_options),
    do: build(Keyword.merge(options, more_options))

  defp build(options) do
    api_key = resolve_key(options[:api_key])
    base_url = options[:base_url]
    mode = derive_mode(api_key)

    if is_nil(mode) and is_nil(base_url), do: raise(ArgumentError, unknown_key_message())

    resolved_mode = mode || :sandbox

    %__MODULE__{
      api_key: api_key,
      base_url: strip_trailing_slashes(base_url || @base_urls[resolved_mode]),
      mode: resolved_mode,
      timeout: options[:timeout] || @default_timeout,
      max_retries: max(0, options[:max_retries] || @default_max_retries),
      transport: options[:transport] || Nombaone.Transport.HTTPC,
      transport_options: options[:transport_options],
      default_headers: options[:default_headers] || %{}
    }
  end

  defp resolve_key(key) when is_binary(key) and key != "", do: key

  defp resolve_key(nil) do
    case System.get_env("NOMBAONE_API_KEY") do
      key when is_binary(key) and key != "" -> key
      _ -> raise(ArgumentError, missing_key_message())
    end
  end

  defp resolve_key(_key), do: raise(ArgumentError, missing_key_message())

  defp derive_mode("nbo_sandbox_" <> _rest), do: :sandbox
  defp derive_mode("nbo_live_" <> _rest), do: :live
  defp derive_mode(_key), do: nil

  defp strip_trailing_slashes(url), do: String.replace_trailing(url, "/", "")

  defp missing_key_message do
    "Missing API key — set the NOMBAONE_API_KEY environment variable, or pass one: " <>
      "Nombaone.new(\"nbo_sandbox_…\"). Create keys in the dashboard under API keys."
  end

  defp unknown_key_message do
    "Unrecognized API key format — expected a key starting with \"nbo_sandbox_\" or " <>
      "\"nbo_live_\". Copy the key exactly as shown in the dashboard, or pass an explicit " <>
      ":base_url if you are targeting a custom host."
  end
end
