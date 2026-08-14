# frozen_string_literal: true

namespace :mail do
  desc "Show outbound mail + queue status"
  task status: :environment do
    settings = ActionMailer::Base.smtp_settings || {}
    puts "delivery_method=#{ActionMailer::Base.delivery_method}"
    puts "perform_deliveries=#{ActionMailer::Base.perform_deliveries}"
    puts "raise_delivery_errors=#{ActionMailer::Base.raise_delivery_errors}"
    puts "smtp_address=#{settings[:address].presence || "(unset)"}"
    puts "smtp_user=#{settings[:user_name].presence || "(unset)"}"
    puts "mail_from=#{ENV["MAIL_FROM"].presence || "(unset)"}"
    puts "admin_notify=#{AppConfig.admin_notify_email}"
    puts "queue_adapter=#{ActiveJob::Base.queue_adapter_name}"
    puts "solid_queue_in_puma=#{ENV["SOLID_QUEUE_IN_PUMA"].presence || "(unset)"}"
    if defined?(SolidQueue::Job)
      puts "solid_queue_ready=#{SolidQueue::ReadyExecution.count}"
      puts "solid_queue_failed=#{SolidQueue::FailedExecution.count}"
    end
  end

  desc "Send a test email to ADMIN_NOTIFY_EMAIL (or TO=address)"
  task test: :environment do
    to = ENV["TO"].presence || AppConfig.admin_notify_email
    abort "Set ADMIN_NOTIFY_EMAIL or TO=" if to.blank?

    if ActionMailer::Base.delivery_method == :smtp && ActionMailer::Base.smtp_settings[:address].blank?
      abort "SMTP_ADDRESS is not set. Mail will not leave the server."
    end

    AdminMailer.smtp_test(to: to).deliver_now
    puts "Sent SMTP test to #{to} via #{ActionMailer::Base.delivery_method}"
  end
end
