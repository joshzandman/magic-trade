require "test_helper"

class RegistrationsControllerTest < ActionDispatch::IntegrationTest
  test "new is public" do
    get new_registration_url
    assert_response :success
  end

  test "create with valid data" do
    assert_difference "User.count", 1 do
      post registration_url, params: {
        user: {
          first_name: "New",
          last_name: "Magician",
          email_address: "newmagician@example.com",
          usa_confirmed: "1",
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end
    assert_redirected_to root_url
    user = User.find_by!(email_address: "newmagician@example.com")
    assert_equal "New Magician", user.display_name
    assert_equal "US", user.country_code
    assert_nil user.paypal_email
    assert LiveEvent.exists?(kind: "signup", actor: user)
  end

  test "create accepts optional paypal email" do
    assert_difference "User.count", 1 do
      post registration_url, params: {
        user: {
          first_name: "Seller",
          last_name: "Ready",
          email_address: "sellerready@example.com",
          paypal_email: "pay@paypal.com",
          usa_confirmed: "1",
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end
    user = User.find_by!(email_address: "sellerready@example.com")
    assert_equal "pay@paypal.com", user.paypal_email
    assert user.can_sell?
  end

  test "new form asks for a USA confirmation instead of a country picker" do
    get new_registration_url
    assert_response :success
    assert_select "input[name='user[paypal_email]']"
    assert_match "optional", response.body
    assert_select "input[name='user[usa_confirmed]']"
    assert_select "input[name='user[country_code]']", count: 0
    assert_match "based in the United States", response.body
  end

  test "create requires USA confirmation" do
    assert_no_difference "User.count" do
      post registration_url, params: {
        user: {
          first_name: "No",
          last_name: "Confirm",
          email_address: "noconfirm@example.com",
          password: "password123",
          password_confirmation: "password123"
        }
      }, headers: geo_headers("US")
    end
    assert_response :unprocessable_entity
    assert_match(/based in the United States/i, response.body)
  end

  test "create ignores a submitted country and stamps US" do
    assert_difference "User.count", 1 do
      post registration_url, params: {
        user: {
          first_name: "Can",
          last_name: "OnUsNet",
          email_address: "canonus@example.com",
          country_code: "CA",
          usa_confirmed: "1",
          password: "password123",
          password_confirmation: "password123"
        }
      }, headers: geo_headers("US")
    end
    assert_equal "US", User.find_by!(email_address: "canonus@example.com").country_code
  end

  test "create requires first and last name" do
    assert_no_difference "User.count" do
      post registration_url, params: {
        user: {
          email_address: "noname@example.com",
          usa_confirmed: "1",
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end
    assert_response :unprocessable_entity
  end

  test "signup from the US stamps country and succeeds" do
    assert_difference "User.count", 1 do
      post registration_url, params: {
        user: {
          first_name: "Usa",
          last_name: "Buyer",
          email_address: "usabuyer@example.com",
          usa_confirmed: "1",
          password: "password123",
          password_confirmation: "password123"
        }
      }, headers: geo_headers("US")
    end
    user = User.find_by!(email_address: "usabuyer@example.com")
    assert_equal "US", user.country_code
    assert_redirected_to root_url
  end

  test "signup from Canada is blocked" do
    assert_no_difference "User.count" do
      post registration_url, params: {
        user: {
          first_name: "Can",
          last_name: "Seller",
          email_address: "canseller@example.com",
          usa_confirmed: "1",
          password: "password123",
          password_confirmation: "password123"
        }
      }, headers: geo_headers("CA")
    end
    assert_redirected_to root_url
    assert_match(/United States/, flash[:alert])
  end

  test "signup form is blocked outside the United States" do
    get new_registration_url, headers: geo_headers("GB")
    assert_response :forbidden
    assert_match "Not available in your region", response.body
    assert_select "form[action=?]", registration_path, count: 0
    assert_select "input[name='user[email_address]']", count: 0
  end

  test "signup create is blocked outside the United States" do
    assert_no_difference "User.count" do
      post registration_url, params: {
        user: {
          first_name: "Blocked",
          last_name: "User",
          email_address: "blocked@example.com",
          usa_confirmed: "1",
          password: "password123",
          password_confirmation: "password123"
        }
      }, headers: geo_headers("GB")
    end
    assert_redirected_to root_url
    assert_match(/United States/, flash[:alert])
  end

  test "sign up from a listing returns to that listing" do
    listing = listings(:active_wand)
    assert_difference "User.count", 1 do
      post registration_url, params: {
        return_to: listing_path(listing),
        user: {
          first_name: "Back",
          last_name: "ToListing",
          email_address: "backtolisting@example.com",
          usa_confirmed: "1",
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end
    assert_redirected_to listing_path(listing)
  end

  test "sign up form keeps listing return_to when switching from sign in" do
    listing = listings(:active_wand)
    get new_registration_url, params: { return_to: listing_path(listing) }
    assert_response :success
    assert_select "input[name=return_to][value=?]", listing_path(listing)
    assert_select "a[href=?]", new_session_path(return_to: listing_path(listing)), text: "Sign in"
  end

  test "create rejects duplicate email" do
    assert_no_difference "User.count" do
      post registration_url, params: {
        user: {
          first_name: "Dup",
          last_name: "User",
          email_address: users(:buyer).email_address,
          usa_confirmed: "1",
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end
    assert_response :unprocessable_entity
  end
end
