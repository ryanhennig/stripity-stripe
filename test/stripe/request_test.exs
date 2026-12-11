defmodule Stripe.RequestTest do
  use ExUnit.Case

  alias Stripe.{Error, HttpStub, Request}

  describe "make_request/1 errors" do
    setup do
      HttpStub.setup()
    end

    for {description, body} <- [
          {"an empty body", ""},
          {"a null error", ~s({"error":null})},
          {"a non-Stripe HTML body", "<html>Service unavailable</html>"}
        ] do
      test "returns a status-based error for #{description}" do
        stub_response({:ok, 503, [{"Request-Id", "req_503"}], unquote(body)})

        assert {:error,
                %Error{
                  source: :stripe,
                  code: :server_error,
                  message: "Something went wrong on Stripe's end.",
                  request_id: "req_503",
                  extra: %{http_status: 503}
                }} = make_get_request("/v1/customers")
      end
    end

    test "returns a structured Stripe error with its request ID" do
      body = ~s({"error":{"type":"invalid_request_error","message":"No such customer","param":"id"}})
      stub_response({:ok, 404, [{"Request-Id", "req_missing"}], body})

      assert {:error,
              %Error{
                source: :stripe,
                code: :invalid_request_error,
                message: "No such customer",
                request_id: "req_missing",
                extra: %{http_status: 404, param: "id"}
              }} = make_get_request("/v1/customers/cus_missing")
    end

    test "preserves the Hackney reason when the HTTP client fails" do
      stub_response({:error, :econnrefused})

      assert {:error,
              %Error{
                source: :network,
                code: :network_error,
                request_id: nil,
                user_message: nil,
                message: message,
                extra: %{hackney_reason: :econnrefused}
              }} = make_get_request("/v1/customers")

      assert message =~ ":econnrefused"
    end

    test "rejects a missing endpoint before making an HTTP call" do
      assert {:error, %Error{source: :internal, code: :invalid_endpoint}} = make_get_request(nil)
    end

    test "rejects an endpoint function that returns a non-string" do
      assert {:error, %Error{source: :internal, code: :endpoint_fun_invalid_result, message: message}} =
               make_get_request(fn %{} -> :invalid end)

      assert message =~ ":invalid"
    end
  end

  defp make_get_request(endpoint) do
    Request.new_request()
    |> Request.put_method(:get)
    |> Request.put_endpoint(endpoint)
    |> Request.make_request()
  end

  defp stub_response(response) do
    HttpStub.expect_request(fn :get, _url, _headers, "", _opts -> response end)
  end

  describe "object expansion" do
    test "prefix_expansions/2 should apply the given prefix to the expansion values" do
      opts = [expand: ["balance_transaction"]]
      request = Request.prefix_expansions(%Request{opts: opts})
      expansions = Keyword.get(request.opts, :expand)

      assert expansions == ["data.balance_transaction"]
    end

    test "prefix_expansions/2 should apply the given prefix to multiple expansion values" do
      opts = [expand: ["balance_transaction", "customer"]]
      request = Request.prefix_expansions(%Request{opts: opts})
      expansions = Keyword.get(request.opts, :expand)

      assert expansions == ["data.balance_transaction", "data.customer"]
    end

    test "prefix_expansions/2 should return the original opts if no expansions specified" do
      opts = []
      request = Request.prefix_expansions(%Request{opts: opts})

      assert request.opts == opts
    end
  end

  describe "new_request/2" do
    test "new_request/1 extracts headers from options and puts it on headers" do
      new_request = Request.new_request(headers: %{foo: "bar"})

      assert new_request.headers == %{
               foo: "bar"
             }
    end
  end
end
