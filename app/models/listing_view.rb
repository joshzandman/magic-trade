class ListingView < ApplicationRecord
  belongs_to :listing

  validates :visitor_key, presence: true
  validates :visitor_key, uniqueness: { scope: :listing_id }
end
