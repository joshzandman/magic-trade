class WishlistItem < ApplicationRecord
  belongs_to :user
  belongs_to :listing

  validates :listing_id, uniqueness: { scope: :user_id }
  validate :cannot_wishlist_own_listing

  private

  def cannot_wishlist_own_listing
    return if listing.blank? || user.blank?
    errors.add(:listing, "can't be your own listing") if listing.user_id == user_id
  end
end
