defmodule Nombaone.Transport.HTTPC do
  @moduledoc """
  The default transport: Erlang's built-in `:httpc`, so the SDK ships with zero
  HTTP dependencies.

  TLS is verified properly — `verify_peer` against the operating system's CA
  trust store, with hostname checking — which `:httpc` does **not** do by
  default. For a payments SDK that is not optional.
  """

  @behaviour Nombaone.Transport

  @impl Nombaone.Transport
  def request(
        %{method: method, url: url, headers: headers, body: body, timeout: timeout},
        _options
      ) do
    ensure_started()

    url_charlist = String.to_charlist(url)

    http_options = [
      timeout: timeout,
      connect_timeout: timeout,
      autoredirect: false,
      ssl: ssl_options(url)
    ]

    options = [body_format: :binary]

    request_argument = build_request(url_charlist, headers, body)

    case :httpc.request(method, request_argument, http_options, options) do
      {:ok, {{_version, status, _reason_phrase}, response_headers, response_body}} ->
        {:ok,
         %{
           status: status,
           headers: normalize_headers(response_headers),
           body: to_binary(response_body)
         }}

      {:error, :timeout} ->
        {:error, {:timeout, :timeout}}

      {:error, {:failed_connect, details} = reason} ->
        # A connect-phase timeout arrives nested inside `failed_connect`.
        if connect_timeout?(details),
          do: {:error, {:timeout, reason}},
          else: {:error, {:connection, reason}}

      {:error, reason} ->
        {:error, {:connection, reason}}
    end
  end

  # Methods without a body use the 2-tuple form; those with a body use the
  # 4-tuple form and must supply the content type separately. We pull the
  # content-type out of the header list so it is sent exactly once.
  defp build_request(url, headers, nil) do
    {url, to_httpc_headers(headers)}
  end

  defp build_request(url, headers, body) do
    {content_type, rest} = split_content_type(headers)
    {url, to_httpc_headers(rest), String.to_charlist(content_type), body}
  end

  defp split_content_type(headers) do
    {matches, rest} =
      Enum.split_with(headers, fn {name, _value} -> String.downcase(name) == "content-type" end)

    content_type =
      case matches do
        [{_name, value} | _] -> value
        [] -> "application/json"
      end

    {content_type, rest}
  end

  defp to_httpc_headers(headers) do
    Enum.map(headers, fn {name, value} ->
      {String.to_charlist(name), String.to_charlist(value)}
    end)
  end

  defp normalize_headers(headers) do
    Enum.map(headers, fn {name, value} ->
      {name |> to_string() |> String.downcase(), to_string(value)}
    end)
  end

  defp to_binary(body) when is_binary(body), do: body
  defp to_binary(body) when is_list(body), do: IO.iodata_to_binary(body)

  defp connect_timeout?(details) when is_list(details) do
    Enum.any?(details, fn
      {:timeout, _} -> true
      :timeout -> true
      _ -> false
    end)
  end

  defp connect_timeout?(_details), do: false

  defp ssl_options(url) do
    host = URI.parse(url).host || ""

    [
      verify: :verify_peer,
      cacerts: cacerts(),
      depth: 3,
      server_name_indication: String.to_charlist(host),
      customize_hostname_check: [
        match_fun: :public_key.pkix_verify_hostname_match_fun(:https)
      ]
    ]
  end

  # The OS CA store is expensive to load; cache it for the life of the VM.
  defp cacerts do
    case :persistent_term.get({__MODULE__, :cacerts}, nil) do
      nil ->
        certs = :public_key.cacerts_get()
        :persistent_term.put({__MODULE__, :cacerts}, certs)
        certs

      certs ->
        certs
    end
  end

  # `:httpc` needs `:inets` (and `:ssl`) started. `extra_applications` handles
  # this when the host app boots `:nombaone`; this makes direct/script use robust
  # too, running the ensure effectively once.
  defp ensure_started do
    if :persistent_term.get({__MODULE__, :started}, false) do
      :ok
    else
      {:ok, _} = Application.ensure_all_started(:inets)
      {:ok, _} = Application.ensure_all_started(:ssl)
      :persistent_term.put({__MODULE__, :started}, true)
      :ok
    end
  end
end
