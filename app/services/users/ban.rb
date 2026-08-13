# frozen_string_literal: true

module Users
  class Ban
    class Error < StandardError; end

    def self.call(user:, by:)
      new(user: user, by: by).call
    end

    def initialize(user:, by:)
      @user = user
      @by = by
    end

    def call
      return @user if @user.banned?
      raise Error, "You can’t ban this user." unless @user.bannable_by?(@by)

      User.transaction do
        @user.update!(banned_at: Time.current)
        @user.remove_marketplace_presence!
        @user.sessions.delete_all
      end

      @user.reload
    end
  end
end
