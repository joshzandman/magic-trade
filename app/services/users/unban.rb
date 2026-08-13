# frozen_string_literal: true

module Users
  class Unban
    class Error < StandardError; end

    def self.call(user:, by:)
      new(user: user, by: by).call
    end

    def initialize(user:, by:)
      @user = user
      @by = by
    end

    def call
      raise Error, "Only an admin can unban a user." unless @by&.admin?
      raise Error, "This user is not banned." unless @user.banned?

      @user.update!(banned_at: nil)
      @user
    end
  end
end
