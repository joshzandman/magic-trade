# frozen_string_literal: true

require "test_helper"
require "aws-sdk-s3"
require "active_storage/service/r2_service"

# Listing photos must land on the Cloudflare R2 service (not local disk) once
# Active Storage is pointed at :cloudflare. AWS is stubbed so CI never hits R2.
class ListingPhotosCloudflareTest < ActionDispatch::IntegrationTest
  setup do
    @seller = users(:seller)
    sign_in_as @seller
    switch_to_stubbed_cloudflare!
  end

  teardown do
    restore_active_storage!
  end

  test "edit upload stores the photo on the cloudflare R2 service" do
    listing = listings(:draft_item)
    listing.photos.purge if listing.photos.attached?

    uploads = subscribe_to_uploads do
      assert_difference -> { listing.reload.photos.attachments.count }, 1 do
        post listing_photos_path(listing),
             params: { photos: [ sample_photo_upload ] },
             as: :turbo_stream
      end
    end

    assert_response :success

    blob = listing.reload.photos.blobs.last
    assert_equal "cloudflare", blob.service_name
    assert_kind_of ActiveStorage::Service::R2Service, blob.service
    assert_equal "magicshire-photos", blob.service.bucket.name
    assert_r2_endpoint blob.service

    assert_equal [ "R2" ], uploads.map { |event| event.payload[:service] }
    assert_includes uploads.map { |event| event.payload[:key] }, blob.key
  end

  test "new listing photos attach on the cloudflare R2 service" do
    uploads = subscribe_to_uploads do
      assert_difference "Listing.count", 1 do
        post listings_url, params: {
          listing: {
            title: "R2 cover shot",
            description: "Stored on Cloudflare",
            condition: "good",
            price_dollars: "25.00",
            publish: "0",
            photos: [ sample_photo_upload ]
          }
        }
      end
    end

    listing = Listing.order(:id).last
    blob = listing.photos.blobs.first

    assert listing.photos.attached?
    assert_equal "cloudflare", blob.service_name
    assert_kind_of ActiveStorage::Service::R2Service, blob.service
    assert_r2_endpoint blob.service
    assert_includes uploads.map { |event| event.payload[:service] }, "R2"
  end

  test "photos do not use the local disk service when cloudflare is active" do
    listing = listings(:draft_item)
    listing.photos.purge if listing.photos.attached?

    post listing_photos_path(listing),
         params: { photos: [ sample_photo_upload ] },
         as: :turbo_stream

    blob = listing.reload.photos.blobs.last
    assert_not_equal "test", blob.service_name
    assert_not_equal "local", blob.service_name
    assert_not_kind_of ActiveStorage::Service::DiskService, blob.service
  end

  private

  def switch_to_stubbed_cloudflare!
    Aws.config.update(stub_responses: true)

    @previous_blob_service = ActiveStorage::Blob.service
    @previous_blob_services = ActiveStorage::Blob.services

    configs = Rails.configuration.active_storage.service_configurations.deep_dup
    configs["cloudflare"] = {
      "service" => "R2",
      "access_key_id" => "test-access-key",
      "secret_access_key" => "test-secret-key",
      "region" => "auto",
      "bucket" => "magicshire-photos",
      "endpoint" => "https://acct123.r2.cloudflarestorage.com"
    }

    ActiveStorage::Blob.services = ActiveStorage::Service::Registry.new(configs)
    ActiveStorage::Blob.service = ActiveStorage::Blob.services.fetch(:cloudflare)
  end

  def restore_active_storage!
    ActiveStorage::Blob.service = @previous_blob_service if defined?(@previous_blob_service)
    ActiveStorage::Blob.services = @previous_blob_services if defined?(@previous_blob_services)
    Aws.config.update(stub_responses: false)
  end

  def subscribe_to_uploads
    events = []
    callback = lambda { |*args| events << ActiveSupport::Notifications::Event.new(*args) }
    ActiveSupport::Notifications.subscribed(callback, "service_upload.active_storage") { yield }
    events
  end

  def assert_r2_endpoint(service)
    endpoint = service.client.client.config.endpoint
    assert_equal "acct123.r2.cloudflarestorage.com", endpoint.host
  end
end
