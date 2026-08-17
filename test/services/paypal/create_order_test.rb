require "test_helper"

class Paypal::CreateOrderTest < ActiveSupport::TestCase
  setup do
    order = orders(:open_checkout)
    @intent = Paypal::CheckoutIntent.new({
      listing_id: order.listing_id,
      buyer_id: order.buyer_id,
      amount_cents: order.amount_cents,
      shipping_cents: order.shipping_cents,
      currency: order.currency
    }.merge(order.shipping_address_attributes))
    @previous_mode = ENV["PAYPAL_MODE"]
    @previous_host = ENV["APP_HOST"]
    ENV["PAYPAL_MODE"] = "sandbox"
    ENV["APP_HOST"] = "https://magicshire.com"
  end

  teardown do
    ENV["PAYPAL_MODE"] = @previous_mode
    @previous_host.nil? ? ENV.delete("APP_HOST") : ENV["APP_HOST"] = @previous_host
  end

  test "return and cancel urls include a paypal return token on the app host" do
    captured = nil
    stub_client = Object.new
    stub_client.define_singleton_method(:post) do |_path, body: nil, **|
      captured = body
      {
        "id" => "PAYPAL-ORDER-1",
        "links" => [ { "rel" => "approve", "href" => "https://www.sandbox.paypal.com/checkoutnow?token=PAYPAL-ORDER-1" } ]
      }
    end
    original_new = Paypal::Client.method(:new)
    Paypal::Client.define_singleton_method(:new) { |*_args, **_kwargs| stub_client }
    begin
      Paypal::CreateOrder.call(@intent)
    ensure
      Paypal::Client.define_singleton_method(:new) do |*args, **kwargs, &block|
        original_new.call(*args, **kwargs, &block)
      end
    end

    context = captured.fetch(:application_context)
    assert_equal "BILLING", context[:landing_page]
    assert_equal "NO_SHIPPING", context[:shipping_preference]
    assert_match %r{\Ahttps://magicshire.com/checkout/complete\?paypal_return=}, context[:return_url]
    assert_match %r{\Ahttps://magicshire.com/checkout/cancel\?paypal_return=}, context[:cancel_url]

    token = URI.decode_www_form(URI.parse(context[:return_url]).query).to_h["paypal_return"]
    loaded = Paypal::CheckoutIntent.load(token)
    assert_equal @intent.listing_id, loaded.listing_id
    assert_equal @intent.buyer_id, loaded.buyer_id
  end
end
