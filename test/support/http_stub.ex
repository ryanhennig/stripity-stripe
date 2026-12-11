defmodule Stripe.HttpStub do
  @moduledoc false

  # Tests that change application configuration must run synchronously.
  def setup do
    put_config(:http_module, __MODULE__)
    :ok
  end

  def put_config(key, value) do
    previous = Application.fetch_env(:stripity_stripe, key)
    Application.put_env(:stripity_stripe, key, value)

    ExUnit.Callbacks.on_exit(fn ->
      case previous do
        {:ok, value} -> Application.put_env(:stripity_stripe, key, value)
        :error -> Application.delete_env(:stripity_stripe, key)
      end
    end)
  end

  def expect_request(callback) do
    Process.put({__MODULE__, :request}, callback)
  end

  def request(method, url, headers, body, opts) do
    case Process.delete({__MODULE__, :request}) do
      nil -> raise "Unexpected HTTP request: #{method} #{url}"
      callback -> callback.(method, url, headers, body, opts)
    end
  end
end
