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

  test "assigns a unique username from email on create" do
    user = User.create!(
      first_name: "Slug",
      last_name: "Tester",
      email_address: "joshzandman@example.com",
      country_code: "US",
      password: "password123",
      password_confirmation: "password123"
    )
    assert_equal "joshzandman", user.username
    assert_equal "joshzandman", user.to_param
  end

  test "rejects reserved usernames" do
    user = users(:buyer)
    user.username = "admin"
    assert_not user.valid?
    assert_includes user.errors[:username], "is reserved"
  end

  test "display_name combines first and last" do
    assert_equal "Demo Seller", users(:seller).display_name
    assert_equal "Demo Seller", users(:seller).legal_name
  end

  test "display_name prefers public_name" do
    seller = users(:seller)
    seller.update!(public_name: "The Wand Shop")
    assert_equal "The Wand Shop", seller.display_name
    assert_equal "Demo Seller", seller.legal_name

    seller.update!(public_name: "  ")
    assert_nil seller.public_name
    assert_equal "Demo Seller", seller.display_name
  end

  test "unshipped_sales_count is paid sales still waiting to ship" do
    assert_equal 1, users(:seller).unshipped_sales_count
    assert_equal 0, users(:buyer).unshipped_sales_count

    Orders::MarkShipped.call(orders(:paid_sale))
    assert_equal 0, users(:seller).unshipped_sales_count
  end

  test "shipping address is optional until any field is filled" do
    user = users(:seller)
    assert user.valid?

    user.ship_to_line1 = "10 Main"
    assert_not user.valid?
    assert user.errors[:ship_to_city].any?

    user.assign_attributes(valid_ship_to)
    assert user.valid?
  end

  test "new users are stamped as United States" do
    user = User.new(
      first_name: "New",
      last_name: "User",
      email_address: "newcountry@example.com",
      password: "password123",
      password_confirmation: "password123"
    )
    assert user.valid?
    assert_equal "US", user.country_code
  end

  test "registration requires a USA confirmation" do
    user = User.new(
      first_name: "New",
      last_name: "User",
      email_address: "newconfirm@example.com",
      password: "password123",
      password_confirmation: "password123"
    )
    user.require_usa_confirmation = true
    assert_not user.valid?
    assert_match(/based in the United States/i, user.errors[:usa_confirmed].to_sentence)

    user.usa_confirmed = "1"
    assert user.valid?
  end

  test "country_code must be US when present" do
    user = users(:buyer)
    user.country_code = "GB"
    assert_not user.valid?
    assert_includes user.errors[:country_code], "is not included in the list"

    user.country_code = "CA"
    assert_not user.valid?

    user.country_code = "US"
    assert user.valid?
    assert_equal "United States", user.country_name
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

  test "admin_notify_emails includes admins and ADMIN_NOTIFY_EMAIL" do
    emails = User.admin_notify_emails
    assert_includes emails, users(:admin).email_address
    assert_includes emails, AppConfig.admin_notify_email
    assert_equal emails, emails.uniq
  end

  test "admin?" do
    assert users(:admin).admin?
    assert_not users(:buyer).admin?
  end

  test "banned?" do
    assert_not users(:seller).banned?
    users(:seller).update!(banned_at: Time.current)
    assert users(:seller).banned?
    assert users(:seller).inactive?
  end

  test "deleted accounts are inactive" do
    user = users(:buyer)
    assert_not user.deleted?
    assert_not user.inactive?
    user.update!(deleted_at: Time.current)
    assert user.deleted?
    assert user.inactive?
    assert_not user.banned?
  end

  test "admin_email prefers the address from before deletion" do
    user = users(:buyer)
    assert_equal user.email_address, user.admin_email

    user.update!(removed_email: "kept@example.com", email_address: "deleted-1@deleted.invalid")
    assert_equal "kept@example.com", user.admin_email
  end

  test "bannable_by rejects self and admins" do
    assert users(:seller).bannable_by?(users(:admin))
    assert_not users(:admin).bannable_by?(users(:admin))
    assert_not users(:seller).bannable_by?(users(:seller))
    assert_not users(:buyer).bannable_by?(users(:seller))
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
