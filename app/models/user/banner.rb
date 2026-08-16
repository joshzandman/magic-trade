# frozen_string_literal: true

module User::Banner
  extend ActiveSupport::Concern

  BANNER_TYPES = %w[image/jpeg image/png image/webp image/gif].freeze
  BANNER_MAX_BYTES = 8.megabytes
  SUNSET_REFRESH_COOLDOWN = 2.minutes

  included do
    has_one_attached :banner
    validate :acceptable_banner, if: -> { banner.attached? }
  end

  class_methods do
    def purge_stale_preview_blobs!(older_than: 1.hour)
      ActiveStorage::Blob.unattached.where("active_storage_blobs.created_at < ?", older_than.ago).find_each(&:purge)
    end
  end

  def custom_banner?
    banner.attached?
  end

  def unsplash_banner?
    !custom_banner? && unsplash_banner.is_a?(Hash) && unsplash_banner["image_url"].present?
  end

  def profile_banner_src(width: 1600, height: 480)
    return banner if custom_banner?
    return unless unsplash_banner?

    Unsplash::RandomSunset.resized_url(unsplash_banner["image_url"], width: width, height: height)
  end

  def unsplash_photographer_name
    unsplash_banner["photographer_name"].presence if unsplash_banner?
  end

  def unsplash_photographer_url
    return unless unsplash_banner?

    Unsplash::RandomSunset.photographer_url(unsplash_banner["photographer_username"])
  end

  def ensure_unsplash_banner!
    Unsplash::RandomSunset.assign!(self)
  end

  def can_refresh_unsplash_banner?
    unsplash_refresh_available_at <= Time.current
  end

  def unsplash_refresh_available_at
    return Time.current if unsplash_banner_refreshed_at.blank?

    unsplash_banner_refreshed_at + SUNSET_REFRESH_COOLDOWN
  end

  def unsplash_refresh_seconds_remaining
    [ (unsplash_refresh_available_at - Time.current).ceil, 0 ].max
  end

  def mark_unsplash_banner_refreshed!
    update_column(:unsplash_banner_refreshed_at, Time.current)
  end

  def attach_banner!(upload)
    return false if upload.blank?

    banner.attach(upload)
    unless valid?
      banner.purge
      return false
    end
    true
  end

  def build_banner_preview_blob(upload)
    return if upload.blank?
    unless upload.content_type.to_s.in?(BANNER_TYPES)
      errors.add(:banner, "must be a JPEG, PNG, WebP, or GIF")
      return
    end
    if upload.size.to_i > BANNER_MAX_BYTES
      errors.add(:banner, "must be smaller than 8 MB")
      return
    end

    self.class.purge_stale_preview_blobs!

    ActiveStorage::Blob.create_and_upload!(
      io: upload,
      filename: upload.original_filename.presence || "banner",
      content_type: upload.content_type
    )
  end

  def replace_banner_blob!(blob)
    previous = banner.attached? ? banner.blob : nil
    if previous && previous.id != blob.id
      purge_custom_banner!
    end
    banner.attach(blob)
  end

  def apply_banner_preview!(preview)
    return false unless preview.is_a?(Hash)

    case preview["kind"]
    when "upload"
      blob = ActiveStorage::Blob.find_signed(preview["signed_id"])
      return false unless blob

      replace_banner_blob!(blob)
      true
    when "unsplash"
      photo = preview["photo"]
      return false unless photo.is_a?(Hash) && photo["image_url"].present?

      purge_custom_banner!
      update!(unsplash_banner: photo)
      Unsplash::RandomSunset.record_download!(photo["download_location"])
      true
    else
      false
    end
  end

  def remove_custom_banner!
    purge_custom_banner!
    ensure_unsplash_banner!
  end

  def purge_custom_banner!
    return unless banner.attached?

    banner.purge
  end

  private

  def acceptable_banner
    unless banner.content_type.in?(BANNER_TYPES)
      errors.add(:banner, "must be a JPEG, PNG, WebP, or GIF")
    end
    if banner.byte_size > BANNER_MAX_BYTES
      errors.add(:banner, "must be smaller than 8 MB")
    end
  end
end
