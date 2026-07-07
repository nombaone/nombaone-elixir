defmodule Nombaone.Model do
  @moduledoc false

  # A tiny macro that turns a field list into a response struct plus a tolerant
  # `cast/1`. Hydration maps each camelCase wire key onto its snake_case struct
  # field, ignores keys the SDK does not know, and keeps the original decoded
  # map under `:__raw__` as a forward-compat escape hatch.
  #
  # Field specs:
  #   * `:field`                  — scalar, wire key is `camelize(:field)`
  #   * `{:field, Module}`        — hydrate the value with `Module.cast/1`
  #                                 (works for a single object or a list)
  #   * `{:field, caster, "wire"}` — explicit wire key (caster may be `nil`)

  defmacro __using__(opts) do
    fields = Keyword.fetch!(opts, :fields)

    quote do
      # Injected as code (not escaped) so module aliases in casters resolve to
      # real atoms; struct field names are then computed at compile time.
      @nombaone_fields unquote(fields)
      defstruct Enum.map(@nombaone_fields, &Nombaone.Model.__field_name__/1) ++ [:__raw__]

      @type t :: %__MODULE__{}

      @doc false
      @spec cast(map()) :: t()
      @spec cast(nil) :: nil
      @spec cast(list()) :: list()
      def cast(nil), do: nil
      def cast(list) when is_list(list), do: Enum.map(list, &cast/1)

      def cast(map) when is_map(map),
        do: Nombaone.Model.__hydrate__(%__MODULE__{}, @nombaone_fields, map)

      def cast(other), do: other
    end
  end

  @doc false
  def __field_name__(name) when is_atom(name), do: name
  def __field_name__({name, _caster}), do: name
  def __field_name__({name, _caster, _wire}), do: name

  @doc false
  def __hydrate__(struct, fields, map) do
    hydrated =
      Enum.reduce(fields, struct, fn field, acc ->
        {name, caster, wire_key} = normalize(field)
        %{acc | name => apply_caster(caster, Map.get(map, wire_key))}
      end)

    %{hydrated | __raw__: map}
  end

  defp normalize(name) when is_atom(name), do: {name, nil, Nombaone.Util.camelize(name)}
  defp normalize({name, caster}), do: {name, caster, Nombaone.Util.camelize(name)}
  defp normalize({name, caster, wire}), do: {name, caster, wire}

  defp apply_caster(_caster, nil), do: nil
  defp apply_caster(nil, value), do: value
  defp apply_caster(module, value) when is_atom(module), do: module.cast(value)
  defp apply_caster(fun, value) when is_function(fun, 1), do: fun.(value)
end
