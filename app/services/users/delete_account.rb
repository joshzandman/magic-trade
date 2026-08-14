# frozen_string_literal: true

module Users
  class DeleteAccount
    class Error < StandardError; end

    CONFIRMATION_WORD = "DELETE"

    def self.call(user:, confirmation:)
      new(user: user, confirmation: confirmation).call
    end

    def initialize(user:, confirmation:)
      @user = user
      @confirmation = confirmation.to_s
    end

    def call
      raise Error, "Type DELETE to confirm." unless @confirmation.strip == CONFIRMATION_WORD
      raise Error, "Admins can’t delete their account here." if @user.admin?
      raise Error, "This account is already deleted." if @user.deleted?

      User.transaction do
        @user.remove_marketplace_presence!
        @user.banner.purge if @user.banner.attached?
        purge_removed_listing_photos
        @user.notifications.delete_all
        @user.listing_flags.delete_all
        @user.active_follows.delete_all
        @user.passive_follows.delete_all
        retire_login!
        @user.sessions.delete_all
      end

      @user.reload
    end

    private

    def purge_removed_listing_photos
      @user.listings.where(status: "removed").find_each do |listing|
        listing.photos.purge if listing.photos.attached?
      end
    end

    def retire_login!
      original_email = @user.email_address
      @user.update!(
        deleted_at: Time.current,
        removed_email: original_email,
        paypal_email: nil,
        email_address: "deleted-#{@user.id}-#{SecureRandom.hex(4)}@deleted.invalid",
        password: SecureRandom.hex(24),
        tos_accepted_at: nil
      )
    end
  end
end
