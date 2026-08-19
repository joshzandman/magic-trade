require "test_helper"

class Admin::UsersControllerTest < ActionDispatch::IntegrationTest
  test "index requires admin" do
    sign_in_as users(:seller)
    get admin_users_url
    assert_redirected_to root_url
  end

  test "admin users pages show legal name instead of display name" do
    seller = users(:seller)
    seller.update!(public_name: "Wand Wizard")
    sign_in_as users(:admin)

    get admin_users_url
    assert_response :success
    assert_match seller.legal_name, response.body
    assert_match "Wand Wizard", response.body

    get admin_user_url(seller)
    assert_response :success
    assert_match seller.legal_name, response.body
    assert_match "Wand Wizard", response.body
  end

  test "admin can list and open a user" do
    sign_in_as users(:admin)
    get admin_users_url
    assert_response :success
    assert_match "#{User.count} users", response.body
    assert_match users(:seller).legal_name, response.body
    assert_match impersonate_admin_user_path(users(:seller)), response.body

    get admin_user_url(users(:seller))
    assert_response :success
    assert_match listings(:active_wand).title, response.body
    assert_select "a[href=?]", listing_path(listings(:active_wand), from: "admin")
    assert_match "View as this user", response.body
    assert_match "Ban user", response.body
  end

  test "admin can search users" do
    sign_in_as users(:admin)
    get admin_users_url, params: { q: users(:buyer).email_address }
    assert_response :success
    assert_match users(:buyer).legal_name, response.body
    assert_no_match users(:seller).email_address, response.body
    assert_match "1 of #{User.count} users", response.body
  end

  test "admin users table scrolls after ten rows and sorts by name or joined" do
    sign_in_as users(:admin)
    get admin_users_url
    assert_response :success
    assert_select ".admin-users-scroll"
    assert_select "a[href=?]", admin_users_path(sort: "name_asc"), text: /Name/
    assert_select "a[href=?]", admin_users_path(sort: "joined_asc"), text: /Joined/

    users(:admin).update_columns(first_name: "Zed", last_name: "Admin", created_at: 4.days.ago)
    users(:seller).update_columns(first_name: "Amy", last_name: "Seller", created_at: 3.days.ago)
    users(:buyer).update_columns(first_name: "Mia", last_name: "Buyer", created_at: 2.days.ago)
    users(:other_seller).update_columns(first_name: "Pat", last_name: "Other", created_at: 1.day.ago)

    get admin_users_url, params: { sort: "name_asc" }
    assert_response :success
    body = response.body
    assert body.index("Amy Seller") < body.index("Mia Buyer")
    assert body.index("Mia Buyer") < body.index("Pat Other")
    assert_select "a[href=?]", admin_users_path(sort: "name_desc"), text: /Name/

    get admin_users_url, params: { sort: "joined_asc" }
    assert_response :success
    body = response.body
    assert body.index("Zed Admin") < body.index("Amy Seller")
    assert body.index("Amy Seller") < body.index("Mia Buyer")
  end

  test "admin user search keeps the current sort" do
    sign_in_as users(:admin)
    get admin_users_url, params: { sort: "name_asc" }
    assert_select "input[name=sort][value=name_asc]"
  end

  test "admin can ban a user and their listings leave the market" do
    seller = users(:seller)
    sign_in_as users(:admin)

    post ban_admin_user_url(seller)
    assert_redirected_to admin_user_url(seller)
    assert seller.reload.banned?
    assert_equal "removed", listings(:active_wand).reload.status
    assert_match(/no longer active/i, flash[:notice].to_s)

    get listings_url
    assert_response :success
    assert_no_match listings(:active_wand).title, response.body
  end

  test "cannot ban another admin" do
    sign_in_as users(:admin)
    other = users(:buyer)
    other.update!(role: "admin", first_name: "Other", last_name: "Admin")

    post ban_admin_user_url(other)
    assert_redirected_to admin_user_url(other)
    assert_not other.reload.banned?
    assert_match(/can’t ban/i, flash[:alert].to_s)
  end

  test "admin can view the app as a member" do
    sign_in_as users(:admin)
    post impersonate_admin_user_url(users(:seller))
    assert_redirected_to my_listings_url
    follow_redirect!
    assert_response :success
    assert_match "Viewing as", response.body
    assert_match users(:seller).display_name, response.body
    assert_match listings(:active_wand).title, response.body

    get my_listings_url(filter: "drafts")
    assert_response :success
    assert_match listings(:draft_item).title, response.body
  end

  test "viewing as a user shows their purchases and sold" do
    sign_in_as users(:admin)
    post impersonate_admin_user_url(users(:buyer))
    follow_redirect!

    get purchases_url
    assert_response :success
    assert_match listings(:sold_item).title, response.body

    delete admin_impersonation_url
    follow_redirect!

    post impersonate_admin_user_url(users(:seller))
    follow_redirect!
    get sold_url
    assert_response :success
    assert_match listings(:sold_item).title, response.body
  end

  test "cannot impersonate an admin" do
    sign_in_as users(:admin)
    post impersonate_admin_user_url(users(:admin))
    assert_redirected_to admin_user_url(users(:admin))
    assert_match(/can’t view the app as another admin/i, flash[:alert].to_s)
  end

  test "member cannot impersonate" do
    sign_in_as users(:seller)
    post impersonate_admin_user_url(users(:buyer))
    assert_redirected_to root_url
  end

  test "deleted account stays identifiable in admin with a Removed pill" do
    seller = users(:seller)
    name = seller.display_name
    email = seller.email_address
    Users::DeleteAccount.call(user: seller, confirmation: "DELETE")

    sign_in_as users(:admin)
    get admin_users_url
    assert_response :success
    assert_match name, response.body
    assert_match email, response.body
    assert_match ">Removed<", response.body
    assert_no_match ">banned<", response.body

    get admin_users_url, params: { q: email }
    assert_response :success
    assert_match name, response.body

    get admin_user_url(seller)
    assert_response :success
    assert_match name, response.body
    assert_match email, response.body
    assert_match ">Removed<", response.body
    assert_no_match "deleted-", response.body
  end

  test "admin can unban a user" do
    seller = users(:seller)
    Users::Ban.call(user: seller, by: users(:admin))

    sign_in_as users(:admin)
    post unban_admin_user_url(seller)
    assert_redirected_to admin_user_url(seller)
    assert_not seller.reload.banned?
    assert_equal "removed", listings(:active_wand).reload.status
  end
end
