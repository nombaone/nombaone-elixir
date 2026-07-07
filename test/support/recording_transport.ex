defmodule Nombaone.Test.RecordingTransport do
  @moduledoc """
  A `Nombaone.Transport` that records every request and always replies with a
  generic success envelope. Used by the conformance suite to capture the
  `METHOD /v1/path` each SDK method emits, without a network.
  """

  @behaviour Nombaone.Transport

  @ok_body Jason.encode!(%{
             "success" => true,
             "statusCode" => 200,
             "data" => %{},
             "meta" => %{"requestId" => "req_conformance"}
           })

  @spec new() :: pid()
  def new do
    {:ok, pid} = Agent.start_link(fn -> [] end)
    pid
  end

  @impl Nombaone.Transport
  def request(request, pid) do
    Agent.update(pid, &[request | &1])
    {:ok, %{status: 200, headers: [{"x-request-id", "req_conformance"}], body: @ok_body}}
  end

  @spec requests(pid()) :: [Nombaone.Transport.request()]
  def requests(pid), do: pid |> Agent.get(&Enum.reverse/1)
end
