require "test_helper"

# Full checkout against a stubbed PayPal REST client (sandbox/live path, not PAYPAL_MODE=mock).
class PaypalCheckoutTest < ActionDispatch::IntegrationTest
  APPROVE_URL = "https://www.sandbox.paypal.com/checkoutnow?token=PAYPAL-ORDER-TEST-1"
  PAYPAL_ORDER_ID = "PAYPAL-ORDER-TEST-1"
  CAPTURE_ID = "CAPTURE-TEST-1"

  setup do
    @buyer = users(:buyer)
    @listing = listings(:cheap_silks)
  end

  test "buy form disables turbo so PayPal redirect is full-page (avoids CORS)" do
    sign_in_as @buyer
    get listing_url(@listing)
    assert_response :success

    assert_select "form[action=?][data-turbo=false]", listing_orders_path(@listing) do
      assert_select "button[type=submit]", text: /Buy with PayPal/
      assert_select "input[name=tos_accepted][required]"
    end
  end

  test "mocked paypal checkout redirects to approve url" do
    sign_in_as @buyer

    with_stubbed_paypal do
      assert_difference "Order.count", 1 do
        post listing_orders_url(@listing), params: { tos_accepted: "1" }
      end
    end

    order = Order.order(:id).last
    assert order.open?
    assert_equal PAYPAL_ORDER_ID, order.paypal_order_id
    assert_equal @buyer, order.buyer
    assert_equal @listing.user, order.seller
    assert_redirected_to APPROVE_URL
    assert_match %r{\Ahttps://www\.sandbox\.paypal\.com/}, response.redirect_url
  end

  test "mocked paypal capture marks order paid and listing sold" do
    sign_in_as @buyer

    order = nil
    with_stubbed_paypal do
      post listing_orders_url(@listing), params: { tos_accepted: "1" }
      order = Order.order(:id).last
      assert_equal PAYPAL_ORDER_ID, order.paypal_order_id

      get capture_order_url(order)
    end

    assert_redirected_to order_url(order)
    order.reload
    assert order.paid?
    assert_equal CAPTURE_ID, order.paypal_capture_id
    assert_equal "sold", order.listing.reload.status
  end

  test "paypal api error cancels order and shows alert" do
    sign_in_as @buyer

    with_stubbed_paypal(fail: true) do
      post listing_orders_url(@listing), params: { tos_accepted: "1" }
    end

    assert_redirected_to listing_url(@listing)
    assert_match(/PayPal/i, flash[:alert].to_s)
    cancelled = Order.order(:id).last
    assert_equal "cancelled", cancelled.status
  end

  private

  def with_stubbed_paypal(fail: false)
    previous_mode = ENV["PAYPAL_MODE"]
    ENV["PAYPAL_MODE"] = "sandbox"

    client = StubPaypalClient.new(fail: fail)
    original_new = Paypal::Client.method(:new)
    Paypal::Client.define_singleton_method(:new) { |*_args, **_kwargs| client }

    yield
  ensure
    Paypal::Client.define_singleton_method(:new) do |*args, **kwargs, &block|
      original_new.call(*args, **kwargs, &block)
    end
    ENV["PAYPAL_MODE"] = previous_mode
  end

  # Minimal stand-in for Paypal::Client — no network.
  class StubPaypalClient
    def initialize(fail: false)
      @fail = fail
    end

    def post(path, body: nil, headers: {})
      raise Paypal::Client::Error.new("stubbed API failure", status: "500") if @fail

      if path.to_s.include?("capture")
        {
          "id" => PAYPAL_ORDER_ID,
          "status" => "COMPLETED",
          "purchase_units" => [
            {
              "payments" => {
                "captures" => [
                  { "id" => CAPTURE_ID, "status" => "COMPLETED" }
                ]
              }
            }
          ]
        }
      else
        {
          "id" => PAYPAL_ORDER_ID,
          "status" => "CREATED",
          "links" => [
            { "rel" => "approve", "href" => APPROVE_URL },
            { "rel" => "self", "href" => "https://api-m.sandbox.paypal.com/v2/checkout/orders/#{PAYPAL_ORDER_ID}" }
          ]
        }
      end
    end

    def get(_path, headers: {})
      {}
    end

    def access_token
      "stub-access-token"
    end
  end
end
