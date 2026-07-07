defmodule NombaoneTest do
  use ExUnit.Case, async: true

  test "version/0 returns the mix project version" do
    assert Nombaone.version() =~ ~r/^\d+\.\d+\.\d+/
  end
end
