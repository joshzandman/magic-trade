require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "requires first and last name" do
    user = User.new(
      email_address: "new@example.com",
      password: "password123",
      password_confirmation: "password123"
    )
    assert_not user.valid?
    assert_includes user.errors[:first_name], "can't be blank"
    assert_includes user.errors[:last_name], "can't be blank"
  end

  test "display_name combines first and last" do
    assert_equal "Demo Seller", users(:seller).display_name
  end

  test "can_sell requires paypal email" do
    seller = users(:seller)
    assert seller.can_sell?

    seller.paypal_email = nil
    assert_not seller.can_sell?

    # Terms alone are not enough — PayPal payee is required to sell.
    buyer = users(:buyer)
    assert buyer.tos_accepted_at.present?
    assert_not buyer.can_sell?

    buyer.paypal_email = "buyer-paypal@example.com"
    assert buyer.can_sell?
  end

  test "admin?" do
    assert users(:admin).admin?
    assert_not users(:buyer).admin?
  end

  test "following?" do
    assert users(:buyer).following?(users(:seller))
    assert_not users(:seller).following?(users(:buyer))
  end

  test "followable when selling or sold" do
    assert users(:seller).followable?
    assert users(:other_seller).followable?
    assert_not users(:buyer).followable?
  end

  test "syncs full name from first and last" do
    user = users(:buyer)
    user.update!(first_name: "Ada", last_name: "Lovelace")
    assert_equal "Ada Lovelace", user.name
    assert_equal "Ada Lovelace", user.display_name
  end
end
