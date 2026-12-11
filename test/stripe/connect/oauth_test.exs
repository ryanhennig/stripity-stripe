defmodule Stripe.Connect.OAuthTest do
  use ExUnit.Case

  alias Stripe.{Error, HttpStub}
  alias Stripe.Connect.OAuth

  setup do
    HttpStub.setup()
    HttpStub.put_config(:connect_client_id, "ca_platform")
    HttpStub.put_config(:api_key, "sk_test_platform")
    :ok
  end

  describe "token/2" do
    test "exchanges an authorization code with the configured API key" do
      HttpStub.expect_request(fn :post, "https://connect.stripe.com/oauth/token", headers, body, _opts ->
        refute List.keymember?(headers, "Authorization", 0)

        assert URI.decode_query(body) == %{
                 "client_secret" => "sk_test_platform",
                 "code" => "ac_code+&",
                 "grant_type" => "authorization_code"
               }

        response =
          ~s({"access_token":"sk_test_connected","livemode":false,"refresh_token":"rt_connected","scope":"read_write","stripe_user_id":"acct_connected","stripe_publishable_key":"pk_test_connected","token_type":"bearer"})

        {:ok, 200, [], response}
      end)

      assert OAuth.token("ac_code+&") ==
               {:ok,
                %{
                  access_token: "sk_test_connected",
                  livemode: false,
                  refresh_token: "rt_connected",
                  scope: "read_write",
                  stripe_user_id: "acct_connected",
                  stripe_publishable_key: "pk_test_connected",
                  token_type: "bearer"
                }}
    end

    test "uses the per-call API key and returns a rejected exchange as a Stripe error" do
      HttpStub.expect_request(fn :post, "https://connect.stripe.com/oauth/token", _headers, body, _opts ->
        assert URI.decode_query(body)["client_secret"] == "sk_test_override"

        {:ok, 400, [{"Request-Id", "req_token"}],
         ~s({"error":"invalid_grant","error_description":"Authorization code expired"})}
      end)

      assert {:error, %Error{source: :stripe, code: :bad_request, request_id: "req_token", extra: %{http_status: 400}}} =
               OAuth.token("ac_expired", api_key: "sk_test_override")
    end
  end

  describe "deauthorize/1" do
    test "posts the platform and connected account IDs with bearer authentication" do
      HttpStub.expect_request(fn :post, "https://connect.stripe.com/oauth/deauthorize", headers, body, _opts ->
        assert {"Authorization", "Bearer sk_test_platform"} in headers

        assert URI.decode_query(body) == %{
                 "client_id" => "ca_platform",
                 "stripe_user_id" => "acct_connected"
               }

        {:ok, 200, [], ~s({"stripe_user_id":"acct_connected"})}
      end)

      assert OAuth.deauthorize("acct_connected") == {:ok, %{stripe_user_id: "acct_connected"}}
    end

    test "returns the Stripe error when deauthorization fails" do
      HttpStub.expect_request(fn :post, "https://connect.stripe.com/oauth/deauthorize", _headers, _body, _opts ->
        {:ok, 401, [{"Request-Id", "req_deauthorize"}],
         ~s({"error":{"type":"authentication_error","message":"API key rejected"}})}
      end)

      assert {:error,
              %Error{
                source: :stripe,
                code: :authentication_error,
                request_id: "req_deauthorize",
                message: "API key rejected",
                extra: %{http_status: 401}
              }} = OAuth.deauthorize("acct_connected")
    end
  end

  describe "authorize_url/2" do
    test "uses the standard endpoint and configured defaults" do
      assert %URI{scheme: "https", host: "connect.stripe.com", path: "/oauth/authorize", query: query} =
               URI.parse(OAuth.authorize_url())

      assert URI.decode_query(query) == %{
               "client_id" => "ca_platform",
               "response_type" => "code",
               "scope" => "read_write"
             }
    end

    test "uses the Express endpoint and encodes only supported parameters" do
      params = %{
        client_id: "ca_override",
        scope: "read_only",
        state: "session+&state",
        redirect_uri: "https://example.test/callback?source=connect&mode=express",
        stripe_user: %{email: "owner+stripe@example.test"},
        unsupported: "ignored"
      }

      assert %URI{scheme: "https", host: "connect.stripe.com", path: "/express/oauth/authorize", query: query} =
               params |> OAuth.authorize_url(:express) |> URI.parse()

      assert URI.decode_query(query) == %{
               "client_id" => "ca_override",
               "response_type" => "code",
               "scope" => "read_only",
               "state" => "session+&state",
               "redirect_uri" => "https://example.test/callback?source=connect&mode=express",
               "stripe_user[email]" => "owner+stripe@example.test"
             }
    end
  end
end
