# frozen_string_literal: true

require "test_helper"
require "active_storage/service/r2_service"

class ActiveStorageR2ServiceTest < ActiveSupport::TestCase
  test "public_url uses the custom public host when set" do
    service = ActiveStorage::Service::R2Service.new(
      access_key_id: "id",
      secret_access_key: "secret",
      region: "auto",
      bucket: "magicshire-photos",
      endpoint: "https://acct123.r2.cloudflarestorage.com",
      public: true,
      public_url: "https://images.example.com"
    )

    assert_equal "https://images.example.com/listings/cover.jpg",
                 service.send(:public_url, "listings/cover.jpg")
  end

  test "checksum options default to when_required for R2 compatibility" do
    service = ActiveStorage::Service::R2Service.new(
      access_key_id: "id",
      secret_access_key: "secret",
      region: "auto",
      bucket: "magicshire-photos",
      endpoint: "https://acct123.r2.cloudflarestorage.com"
    )

    client_config = service.instance_variable_get(:@client).client.config
    assert_equal "when_required", client_config.request_checksum_calculation
    assert_equal "when_required", client_config.response_checksum_validation
  end
end
