defmodule Nombaone.ClientTest do
  # Not async: several tests mutate the NOMBAONE_API_KEY environment variable.
  use ExUnit.Case, async: false

  describe "new/2 mode + host derivation" do
    test "derives sandbox from the key prefix" do
      client = Nombaone.new("nbo_sandbox_abc")
      assert client.mode == :sandbox
      assert client.base_url == "https://sandbox.api.nombaone.xyz"
    end

    test "derives live from the key prefix" do
      client = Nombaone.new("nbo_live_abc")
      assert client.mode == :live
      assert client.base_url == "https://api.nombaone.xyz"
    end

    test "an explicit base_url wins and is stripped of trailing slashes" do
      client = Nombaone.new("nbo_sandbox_abc", base_url: "http://localhost:8611//")
      assert client.base_url == "http://localhost:8611"
    end
  end

  describe "new/2 configuration" do
    test "defaults timeout and max_retries" do
      client = Nombaone.new("nbo_sandbox_abc")
      assert client.timeout == 30_000
      assert client.max_retries == 2
      assert client.transport == Nombaone.Transport.HTTPC
    end

    test "accepts overrides" do
      client =
        Nombaone.new("nbo_sandbox_abc",
          timeout: 5_000,
          max_retries: 5,
          default_headers: %{"x-a" => "1"}
        )

      assert client.timeout == 5_000
      assert client.max_retries == 5
      assert client.default_headers == %{"x-a" => "1"}
    end

    test "clamps a negative max_retries to zero" do
      assert Nombaone.new("nbo_sandbox_abc", max_retries: -3).max_retries == 0
    end

    test "accepts a keyword-only form" do
      client = Nombaone.new(api_key: "nbo_live_abc", timeout: 1_000)
      assert client.mode == :live
      assert client.timeout == 1_000
    end
  end

  describe "new/2 from the environment" do
    test "reads NOMBAONE_API_KEY when no key is passed" do
      System.put_env("NOMBAONE_API_KEY", "nbo_sandbox_from_env")
      on_exit(fn -> System.delete_env("NOMBAONE_API_KEY") end)

      client = Nombaone.new()
      assert client.mode == :sandbox
      assert client.api_key == "nbo_sandbox_from_env"
    end
  end

  describe "new/2 validation" do
    test "raises with an actionable message when the key is missing" do
      System.delete_env("NOMBAONE_API_KEY")

      assert_raise ArgumentError, ~r/Missing API key/, fn -> Nombaone.new() end
    end

    test "raises when the key prefix is unrecognized and no base_url is given" do
      assert_raise ArgumentError, ~r/Unrecognized API key format/, fn ->
        Nombaone.new("sk_live_wrongvendor")
      end
    end

    test "accepts an unknown prefix when an explicit base_url is provided" do
      client = Nombaone.new("custom_key", base_url: "http://localhost:8611")
      assert client.mode == :sandbox
      assert client.base_url == "http://localhost:8611"
    end
  end
end
