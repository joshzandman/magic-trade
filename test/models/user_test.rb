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

  test "can_sell requires paypal and tos" do
    seller = users(:seller)
    assert seller.can_sell?

    seller.paypal_email = nil
    assert_not seller.can_sell?

    buyer = users(:buyer)
    assert_not buyer.can_sell?
  end

  test "admin?" do
    assert users(:admin).admin?
    assert_not users(:buyer).admin?
  end

  test "following?" do
    assert users(:buyer).following?(users(:seller))
    assert_not users(:seller).following?(users(:buyer))
  end

  test "syncs full name from first and last" do
    user = users(:buyer)
    user.update!(first_name: "Ada", last_name: "Lovelace")
    assert_equal "Ada Lovelace", user.name
    assert_equal "Ada Lovelace", user.display_name
  end
end
