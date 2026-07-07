defmodule Nombaone.Test.WireCase do
  @moduledoc """
  Shared helpers for resource wire tests: a mock-transport-backed client, and
  accessors for the request the SDK produced.
  """

  use ExUnit.CaseTemplate

  alias Nombaone.Test.MockTransport

  using do
    quote do
      alias Nombaone.Test.MockTransport
      import Nombaone.Test.WireCase
    end
  end

  @doc "A client wired to a mock transport returning one canned success response."
  def mock(response) do
    pid = MockTransport.new([response])
    client = Nombaone.new("nbo_sandbox_key", transport: MockTransport, transport_options: pid)
    {client, pid}
  end

  @doc "A client wired to a mock transport returning `responses` in order."
  def mock_seq(responses) do
    pid = MockTransport.new(responses)
    client = Nombaone.new("nbo_sandbox_key", transport: MockTransport, transport_options: pid)
    {client, pid}
  end

  @doc "The single request the SDK sent."
  def request(pid), do: pid |> MockTransport.requests() |> hd()

  @doc "Read one header value from a recorded request."
  def header(request, name),
    do: Enum.find_value(request.headers, fn {k, v} -> if k == name, do: v end)

  @doc "The decoded JSON body of a recorded request."
  def body(request), do: Jason.decode!(request.body)
end
