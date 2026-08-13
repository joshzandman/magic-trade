# frozen_string_literal: true

require "active_storage/service/s3_service"

# Cloudflare R2 is S3-compatible, but newer AWS SDKs send checksums R2 rejects.
# Optional CLOUDFLARE_R2_PUBLIC_URL serves stable CDN URLs instead of signed ones.
class ActiveStorage::Service::R2Service < ActiveStorage::Service::S3Service
  def initialize(public_url: nil, **options)
    options[:force_path_style] = true
    options[:region] ||= "auto"
    options[:request_checksum_calculation] ||= "when_required"
    options[:response_checksum_validation] ||= "when_required"

    @public_host = public_url.to_s.strip.chomp("/")
    super(**options)
  end

  private

  def public_url(key, **)
    return "#{@public_host}/#{key}" if @public_host.present?

    super
  end
end
