defmodule Nombaone.Resource do
  @moduledoc false

  # Shared base for resource namespaces. `use Nombaone.Resource` brings in the
  # `Nombaone.API` alias and the `unwrap!/1` helper that every `!` variant uses
  # to turn `{:ok, value}` into `value` and `{:error, error}` into a raise.

  defmacro __using__(_opts) do
    quote do
      alias Nombaone.API
      import Nombaone.Resource, only: [unwrap!: 1]
      import Nombaone.Util, only: [encode_segment: 1]
    end
  end

  @doc false
  @spec unwrap!({:ok, value} | {:error, Exception.t()}) :: value when value: term()
  def unwrap!({:ok, value}), do: value
  def unwrap!({:error, error}), do: raise(error)
end
