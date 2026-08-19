require "test_helper"

class OrderMailerTest < ActionMailer::TestCase
  test "order_shipped_buyer" do
    order = orders(:paid_sale)
    order.update!(shipped_at: Time.current, tracking_number: "9400111899223")
    email = OrderMailer.order_shipped_buyer(order)

    assert_emails 1 do
      email.deliver_now
    end

    assert_equal [ order.buyer.email_address ], email.to
    assert_match "shipped", email.subject
    assert_match order.listing.title, email.body.encoded
    assert_match "9400111899223", email.body.encoded
    assert_match "/orders/#{order.id}", email.body.encoded
  end

  test "review_request" do
    order = orders(:paid_sale)
    email = OrderMailer.review_request(order)

    assert_emails 1 do
      email.deliver_now
    end

    assert_equal [ order.buyer.email_address ], email.to
    assert_match "Please leave a review for", email.subject
    assert_match order.listing.title, email.subject
    assert_match "Please leave me a review for", email.body.encoded
    assert_match order.listing.title, email.body.encoded
    assert_match order.seller.display_name, email.body.encoded
    assert_match "/orders/#{order.id}", email.body.encoded
  end

  test "order_paid_seller" do
    order = orders(:paid_sale)
    email = OrderMailer.order_paid_seller(order)

    assert_emails 1 do
      email.deliver_now
    end

    assert_equal [ order.seller.email_address ], email.to
    assert_match "Sold", email.subject
    assert_match order.listing.title, email.body.encoded
  end
end
