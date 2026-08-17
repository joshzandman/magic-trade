ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

# Never hit real PayPal during tests (dotenv may load sandbox keys from .env).
# Individual tests can temporarily set PAYPAL_MODE and replace Paypal::Client.new.
ENV["PAYPAL_MODE"] = "mock"
ENV["UNSPLASH_ACCESS_KEY"] = ""

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    setup :attach_fixture_listing_photos

    def sample_photo_path
      Rails.root.join("test/fixtures/files/sample.jpg")
    end

    def sample_photo_upload
      Rack::Test::UploadedFile.new(sample_photo_path, "image/jpeg")
    end

    def geo_headers(country)
      { "CF-IPCountry" => country.to_s }
    end

    def valid_ship_to
      {
        ship_to_name: "Demo Buyer",
        ship_to_line1: "123 Oak St",
        ship_to_city: "Austin",
        ship_to_state: "TX",
        ship_to_postal_code: "78701"
      }
    end

    # Fixtures don't include ActiveStorage blobs; attach a default photo so
    # listings can be updated under the required-photo validation.
    def attach_fixture_listing_photos
      Listing.find_each do |listing|
        next if listing.photos.attached?

        listing.photos.attach(
          io: File.open(sample_photo_path, "rb"),
          filename: "sample.jpg",
          content_type: "image/jpeg"
        )
      end
    end
  end
end

class ActionDispatch::IntegrationTest
  def sign_in_as(user)
    post session_url, params: {
      email_address: user.email_address,
      password: "password123"
    }
    follow_redirect! if response.redirect?
  end

  def sample_photo_upload
    Rack::Test::UploadedFile.new(
      Rails.root.join("test/fixtures/files/sample.jpg"),
      "image/jpeg"
    )
  end

  def geo_headers(country)
    { "CF-IPCountry" => country.to_s }
  end

  def valid_ship_to
    {
      ship_to_name: "Demo Buyer",
      ship_to_line1: "123 Oak St",
      ship_to_city: "Austin",
      ship_to_state: "TX",
      ship_to_postal_code: "78701"
    }
  end
end
