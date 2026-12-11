defmodule Stripe.UtilTest do
  use ExUnit.Case

  import Stripe.Util

  describe "map_keys_to_atoms/1" do
    test "converts only root string keys and keeps existing atom keys" do
      assert map_keys_to_atoms(%{"customer" => %{"id" => "cus_123"}, :active => true}) ==
               %{customer: %{"id" => "cus_123"}, active: true}
    end

    test "rejects a string key without an existing atom" do
      unknown_key = "unknown_stripe_key_" <> Integer.to_string(System.unique_integer([:positive]))

      assert_raise ArgumentError, fn -> map_keys_to_atoms(%{unknown_key => true}) end
    end
  end

  describe "atomize_keys/1" do
    test "converts string keys inside nested maps and lists while preserving scalar values" do
      assert atomize_keys(%{
               :active => true,
               "customers" => [%{"id" => "cus_123", "metadata" => %{"name" => "Sample"}}, nil],
               "data" => []
             }) == %{active: true, customers: [%{id: "cus_123", metadata: %{name: "Sample"}}, nil], data: []}
    end
  end

  test "module_to_string/1 removes the Elixir namespace prefix" do
    assert module_to_string(Stripe.Connect.OAuth) == "Stripe.Connect.OAuth"
    assert module_to_string(:hackney) == "hackney"
  end

  test "normalize_id/1 accepts a bare ID or extracts it from a struct" do
    assert normalize_id("cus_123") == "cus_123"
    assert normalize_id(%Stripe.Customer{id: "cus_123"}) == "cus_123"
  end

  describe "object_name_to_module/1" do
    test "converts all object names to their proper modules" do
      assert object_name_to_module("account") == Stripe.Account
      assert object_name_to_module("application_fee") == Stripe.ApplicationFee
      assert object_name_to_module("fee_refund") == Stripe.FeeRefund
      assert object_name_to_module("bank_account") == Stripe.BankAccount
      assert object_name_to_module("card") == Stripe.Card
      assert object_name_to_module("coupon") == Stripe.Coupon
      assert object_name_to_module("customer") == Stripe.Customer
      assert object_name_to_module("dispute") == Stripe.Dispute
      assert object_name_to_module("event") == Stripe.Event
      assert object_name_to_module("external_account") == Stripe.ExternalAccount
      assert object_name_to_module("file") == Stripe.File
      assert object_name_to_module("invoice") == Stripe.Invoice
      assert object_name_to_module("invoiceitem") == Stripe.Invoiceitem
      assert object_name_to_module("line_item") == Stripe.LineItem
      assert object_name_to_module("list") == Stripe.List
      assert object_name_to_module("order") == Stripe.Order
      assert object_name_to_module("payment_intent") == Stripe.PaymentIntent
      assert object_name_to_module("payment_link") == Stripe.PaymentLink
      assert object_name_to_module("plan") == Stripe.Plan
      assert object_name_to_module("price") == Stripe.Price
      assert object_name_to_module("product") == Stripe.Product
      assert object_name_to_module("refund") == Stripe.Refund
      assert object_name_to_module("setup_intent") == Stripe.SetupIntent
      assert object_name_to_module("subscription") == Stripe.Subscription
      assert object_name_to_module("subscription_item") == Stripe.SubscriptionItem
      assert object_name_to_module("topup") == Stripe.Topup
      assert object_name_to_module("transfer") == Stripe.Transfer
      assert object_name_to_module("transfer_reversal") == Stripe.TransferReversal
      assert object_name_to_module("token") == Stripe.Token

      assert object_name_to_module("billing_portal.session") == Stripe.BillingPortal.Session
      assert object_name_to_module("checkout.session") == Stripe.Checkout.Session

      assert object_name_to_module("identity.verification_report") ==
               Stripe.Identity.VerificationReport

      assert object_name_to_module("identity.verification_session") ==
               Stripe.Identity.VerificationSession

      assert object_name_to_module("issuing.authorization") == Stripe.Issuing.Authorization
      assert object_name_to_module("issuing.card") == Stripe.Issuing.Card
      assert object_name_to_module("issuing.cardholder") == Stripe.Issuing.Cardholder
      assert object_name_to_module("issuing.transaction") == Stripe.Issuing.Transaction
      assert object_name_to_module("radar.early_fraud_warning") == Stripe.Radar.EarlyFraudWarning
      assert object_name_to_module("reporting.report_type") == Stripe.Reporting.ReportType
      assert object_name_to_module("reporting.report_run") == Stripe.Reporting.ReportRun
      assert object_name_to_module("tax_id") == Stripe.TaxId
      assert object_name_to_module("terminal.reader") == Stripe.Terminal.Reader
      assert object_name_to_module("terminal.location") == Stripe.Terminal.Location
      assert object_name_to_module("terminal.connection_token") == Stripe.Terminal.ConnectionToken
      assert object_name_to_module("test_helpers.test_clock") == Stripe.TestHelpers.TestClock
      assert object_name_to_module("usage_record") == Stripe.UsageRecord
      assert object_name_to_module("usage_record_summary") == Stripe.UsageRecordSummary
    end
  end

  describe "multipart_key/1" do
    test "handle all multipart keys" do
      assert multipart_key(:file) == :file
      assert multipart_key(:foo) == "foo"
      assert multipart_key("foo") == "foo"
    end
  end
end
