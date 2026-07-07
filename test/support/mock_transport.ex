defmodule Nombaone.Test.MockTransport do
  @moduledoc """
  A programmable, recording `Nombaone.Transport` for unit tests.

  Start it with an ordered list of canned outcomes — each a `{:ok, response}`
  or `{:error, failure}` — and it hands them back one per request while
  recording every request it saw.

      transport = MockTransport.new([MockTransport.json(200, envelope(%{"id" => "x"}))])
      client = Nombaone.new("nbo_sandbox_key", transport: MockTransport, transport_options: transport)
      ...
      [request] = MockTransport.requests(transport)
  """

  @behaviour Nombaone.Transport

  @doc "Start a mock holding an ordered list of outcomes. Returns the `transport_options`."
  @spec new([{:ok, map()} | {:error, term()}]) :: pid()
  def new(outcomes) when is_list(outcomes) do
    {:ok, pid} = Agent.start_link(fn -> %{outcomes: outcomes, requests: []} end)
    pid
  end

  @impl Nombaone.Transport
  def request(request, pid) do
    Agent.get_and_update(pid, fn state ->
      state = %{state | requests: state.requests ++ [request]}

      case state.outcomes do
        [outcome | rest] -> {outcome, %{state | outcomes: rest}}
        [] -> raise "MockTransport: no more canned outcomes for #{inspect(request)}"
      end
    end)
  end

  @doc "Every request the mock received, in order."
  @spec requests(pid()) :: [Nombaone.Transport.request()]
  def requests(pid), do: Agent.get(pid, & &1.requests)

  @doc "How many requests the mock received."
  @spec request_count(pid()) :: non_neg_integer()
  def request_count(pid), do: pid |> requests() |> length()

  @doc "Build an `{:ok, response}` with a JSON-encoded body."
  @spec json(non_neg_integer(), map() | String.t(), [{String.t(), String.t()}]) ::
          {:ok, Nombaone.Transport.response()}
  def json(status, body, headers \\ [])

  def json(status, body, headers) when is_map(body),
    do: json(status, Jason.encode!(body), headers)

  def json(status, body, headers) when is_binary(body),
    do: {:ok, %{status: status, headers: headers, body: body}}

  @doc "A success envelope body: `{success, statusCode, data, pagination?, meta}`."
  @spec envelope(term(), keyword()) :: map()
  def envelope(data, opts \\ []) do
    request_id = Keyword.get(opts, :request_id, "req_test")
    status = Keyword.get(opts, :status, 200)

    base = %{
      "success" => true,
      "statusCode" => status,
      "data" => data,
      "meta" => %{"requestId" => request_id}
    }

    case Keyword.get(opts, :pagination) do
      nil -> base
      pagination -> Map.put(base, "pagination", pagination)
    end
  end

  @doc "An error envelope body: `{success: false, statusCode, error, meta}`."
  @spec error_envelope(String.t(), keyword()) :: map()
  def error_envelope(code, opts \\ []) do
    error =
      %{"code" => code, "message" => Keyword.get(opts, :message, "Something went wrong")}
      |> put_optional("hint", Keyword.get(opts, :hint))
      |> put_optional("docUrl", Keyword.get(opts, :doc_url))
      |> put_optional("fields", Keyword.get(opts, :fields))

    %{
      "success" => false,
      "statusCode" => Keyword.get(opts, :status, 400),
      "error" => error,
      "meta" => %{"requestId" => Keyword.get(opts, :request_id, "req_err")}
    }
  end

  defp put_optional(map, _key, nil), do: map
  defp put_optional(map, key, value), do: Map.put(map, key, value)
end
