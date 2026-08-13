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
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end
    assert_redirected_to root_url
    user = User.find_by!(email_address: "newmagician@example.com")
    assert_equal "New Magician", user.display_name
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
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end
    user = User.find_by!(email_address: "sellerready@example.com")
    assert_equal "pay@paypal.com", user.paypal_email
    assert user.can_sell?
  end

  test "new form includes optional paypal field" do
    get new_registration_url
    assert_response :success
    assert_select "input[name='user[paypal_email]']"
    assert_match "optional", response.body
  end

  test "create requires first and last name" do
    assert_no_difference "User.count" do
      post registration_url, params: {
        user: {
          email_address: "noname@example.com",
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
          password: "password123",
          password_confirmation: "password123"
        }
      }, headers: geo_headers("US")
    end
    user = User.find_by!(email_address: "usabuyer@example.com")
    assert_equal "US", user.country_code
    assert_redirected_to root_url
  end

  test "signup from Canada is allowed" do
    assert_difference "User.count", 1 do
      post registration_url, params: {
        user: {
          first_name: "Can",
          last_name: "Seller",
          email_address: "canseller@example.com",
          password: "password123",
          password_confirmation: "password123"
        }
      }, headers: geo_headers("CA")
    end
    assert_equal "CA", User.find_by!(email_address: "canseller@example.com").country_code
  end

  test "signup form is blocked outside the US and Canada" do
    get new_registration_url, headers: geo_headers("GB")
    assert_response :forbidden
    assert_match "Not available in your region", response.body
    assert_select "form[action=?]", registration_path, count: 0
    assert_select "input[name='user[email_address]']", count: 0
  end

  test "signup create is blocked outside the US and Canada" do
    assert_no_difference "User.count" do
      post registration_url, params: {
        user: {
          first_name: "Blocked",
          last_name: "User",
          email_address: "blocked@example.com",
          password: "password123",
          password_confirmation: "password123"
        }
      }, headers: geo_headers("GB")
    end
    assert_redirected_to root_url
    assert_match(/United States and Canada/, flash[:alert])
  end

  test "create rejects duplicate email" do
    assert_no_difference "User.count" do
      post registration_url, params: {
        user: {
          first_name: "Dup",
          last_name: "User",
          email_address: users(:buyer).email_address,
          password: "password123",
          password_confirmation: "password123"
        }
      }
    end
    assert_response :unprocessable_entity
  end
end
