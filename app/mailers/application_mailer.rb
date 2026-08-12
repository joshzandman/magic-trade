class ApplicationMailer < ActionMailer::Base
  default from: -> { ENV.fetch("MAIL_FROM", "MagicShire <noreply@magicshire.local>") }
  layout "mailer"
end
