require "test_helper"

class Users::DeleteAccountTest < ActiveSupport::TestCase
  test "requires typing DELETE" do
    seller = users(:seller)

    error = assert_raises(Users::DeleteAccount::Error) do
      Users::DeleteAccount.call(user: seller, confirmation: "delete")
    end
    assert_match(/Type DELETE/i, error.message)
    assert_not seller.reload.deleted?
  end

  test "retires login but keeps name and email for admin" do
    seller = users(:seller)
    original_email = seller.email_address
    original_name = seller.display_name
    listing = listings(:active_wand)

    Users::DeleteAccount.call(user: seller, confirmation: "DELETE")

    seller.reload
    assert seller.deleted?
    assert seller.inactive?
    assert_equal original_name, seller.display_name
    assert_equal original_email, seller.removed_email
    assert_equal original_email, seller.admin_email
    assert_nil seller.paypal_email
    assert_not_equal original_email, seller.email_address
    assert_equal "removed", listing.reload.status
    assert_equal 0, seller.sessions.count
    assert_equal 0, seller.saved_searches.count
    assert_equal 0, seller.wishlist_items.count
    assert_nil User.find_by(email_address: original_email)
  end

  test "keeps paid orders and sold listings on record" do
    seller = users(:seller)
    sold = listings(:sold_item)
    order = orders(:paid_sale)

    Users::DeleteAccount.call(user: seller, confirmation: "DELETE")

    assert_equal "sold", sold.reload.status
    assert_equal seller.id, order.reload.seller_id
    assert Order.exists?(order.id)
  end

  test "admins cannot delete their account this way" do
    error = assert_raises(Users::DeleteAccount::Error) do
      Users::DeleteAccount.call(user: users(:admin), confirmation: "DELETE")
    end
    assert_match(/Admins/i, error.message)
    assert_not users(:admin).reload.deleted?
  end
end
