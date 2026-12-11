defmodule Stripe.ErrorTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Stripe.Error

  describe "from_stripe_error/3" do
    for {status, code} <- [
          {401, :unauthorized},
          {402, :request_failed},
          {404, :not_found},
          {409, :conflict},
          {429, :too_many_requests},
          {500, :server_error},
          {502, :server_error},
          {503, :server_error},
          {504, :server_error}
        ] do
      test "maps HTTP #{status} to #{code} without Stripe error data" do
        status = unquote(status)
        code = unquote(code)

        assert %Error{
                 source: :stripe,
                 code: ^code,
                 request_id: nil,
                 user_message: nil,
                 extra: %{http_status: ^status}
               } = Error.from_stripe_error(status, nil, nil)
      end
    end

    test "uses the unknown error fallback for unmapped statuses" do
      assert %Error{
               source: :stripe,
               code: :unknown_error,
               message: "An unknown HTTP code of 418 was received.",
               extra: %{http_status: 418}
             } = Error.from_stripe_error(418, nil, nil)
    end

    test "falls back to the HTTP status when the error data has no type" do
      assert Error.from_stripe_error(503, %{"message" => "Unavailable"}, "req_503") ==
               Error.from_stripe_error(503, nil, "req_503")
    end

    test "preserves card decline details and exposes the Stripe message to the user" do
      data = %{
        "type" => "card_error",
        "message" => "Your card was declined.",
        "code" => "card_declined",
        "decline_code" => "insufficient_funds",
        "param" => "source",
        "charge" => "ch_declined"
      }

      assert %Error{
               source: :stripe,
               code: :card_error,
               message: "Your card was declined.",
               user_message: "Your card was declined.",
               request_id: "req_declined",
               extra: %{
                 http_status: 402,
                 raw_error: ^data,
                 card_code: :card_declined,
                 decline_code: "insufficient_funds",
                 param: "source",
                 charge_id: "ch_declined"
               }
             } = Error.from_stripe_error(402, data, "req_declined")
    end

    test "works with no error data" do
      error = Error.from_stripe_error(400, nil, "id")
      assert error.code == :bad_request
      assert error.extra.http_status == 400

      message = "The request was unacceptable, often due to missing a required parameter."
      assert error.message == message

      assert error.request_id == "id"
      assert error.source == :stripe
      assert error.user_message == nil
    end

    test "works with an invalid request error due to an unexpected param" do
      error_data = %{
        "message" => "Received unknown parameter: type",
        "param" => "type",
        "type" => "invalid_request_error"
      }

      error = Error.from_stripe_error(400, error_data, "id")
      assert error.code == :invalid_request_error
      assert error.extra.http_status == 400
      assert error.extra.param == "type"
      assert error.extra.raw_error == error_data
      assert error.message == "Received unknown parameter: type"
      assert error.request_id == "id"
      assert error.source == :stripe
      assert error.user_message == nil
    end

    test "generates message if error payload does not have one" do
      error_data = %{
        "type" => "invalid_request_error"
      }

      error = Error.from_stripe_error(400, error_data, "id")
      assert error.code == :invalid_request_error
      assert error.extra.http_status == 400
      assert error.extra.raw_error == error_data
      assert error.message == "Your request had invalid parameters."
      assert error.request_id == "id"
      assert error.source == :stripe
      assert error.user_message == nil
    end
  end
end
