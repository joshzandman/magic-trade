module Listing::Photos
  extend ActiveSupport::Concern

  included do
    has_many_attached :photos
    validate :photo_count_limits
    after_save :sync_photos_order!
  end

  def ordered_photo_attachments
    attachments = photos.attachments.to_a
    return attachments if photos_order.blank?

    order = Array(photos_order).map(&:to_i)
    attachments.sort_by { |attachment| order.index(attachment.id) || 1_000 }
  end

  def ordered_photos
    ordered_photo_attachments.map(&:blob)
  end

  def cover_photo
    ordered_photo_attachments.first
  end

  def photo_slots_remaining
    [ Listing::MAX_PHOTOS - photos.attachments.size, 0 ].max
  end

  def apply_photo_order!(ordered_ids)
    ids = Array(ordered_ids).map(&:to_i)
    existing = photos.attachments.pluck(:id)
    cleaned = ids.select { |id| existing.include?(id) }
    cleaned.concat(existing - cleaned)
    update_column(:photos_order, cleaned)
  end

  def remove_photos_by_ids!(ids)
    ids = Array(ids).map(&:to_i).reject(&:zero?)
    return if ids.empty?

    remaining = photos.attachments.where.not(id: ids).count
    if remaining < 1 && !draft?
      errors.add(:photos, "must keep at least one photo")
      return false
    end

    photos.attachments.where(id: ids).find_each(&:purge)
    if photos_order.present?
      update_column(:photos_order, Array(photos_order).map(&:to_i) - ids)
    end
    true
  end

  # Attach uploaded files without exceeding MAX_PHOTOS. Adds validation errors
  # when over capacity; still attaches up to the remaining slots when possible.
  # Returns true when any files were attached and persisted.
  def attach_photos_within_limit!(files)
    files = Array(files).reject(&:blank?)
    return false if files.empty?

    slots = photo_slots_remaining
    if slots <= 0
      errors.add(:photos, "can have at most #{Listing::MAX_PHOTOS} photos")
      return false
    end

    if files.size > slots
      errors.add(
        :photos,
        "can have at most #{Listing::MAX_PHOTOS} photos (#{slots} slot#{'s' if slots != 1} left)"
      )
      files = files.first(slots)
    end

    before = photos.attachments.count
    # ActiveStorage may save the parent record; draft validations must allow incomplete shells.
    photos.attach(files)

    # Only reload persisted records (new listings in #create are not saved yet).
    if persisted?
      reload
      unless photos.attachments.count > before
        errors.add(:photos, "could not be uploaded — try again")
        return false
      end
    end

    true
  end

  private

  def photo_count_limits
    count = photos.attachments.size
    # Drafts may be empty while the seller uploads and arranges photos.
    # Published / sold / removed rows always need at least one photo on record.
    if count < 1 && !draft?
      errors.add(:photos, "must include at least one photo")
    end
    errors.add(:photos, "can have at most #{Listing::MAX_PHOTOS} photos") if count > Listing::MAX_PHOTOS
  end

  def sync_photos_order!
    return unless photos.attached?

    existing_ids = photos.attachments.pluck(:id)
    order = Array(photos_order).map(&:to_i) & existing_ids
    missing = existing_ids - order
    new_order = order + missing
    return if new_order == Array(photos_order).map(&:to_i)

    update_column(:photos_order, new_order)
  end
end
