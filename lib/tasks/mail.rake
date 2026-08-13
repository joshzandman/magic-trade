# frozen_string_literal: true

namespace :mail do
  desc "Send a test email to ADMIN_NOTIFY_EMAIL (or TO=address)"
  task test: :environment do
    to = ENV["TO"].presence || AppConfig.admin_notify_email
    abort "Set ADMIN_NOTIFY_EMAIL or TO=" if to.blank?

    AdminMailer.smtp_test(to: to).deliver_now
    puts "Sent SMTP test to #{to} via #{ActionMailer::Base.delivery_method}"
  end
end
