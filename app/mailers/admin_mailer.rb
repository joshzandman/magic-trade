class AdminMailer < ApplicationMailer
  def pending_approval(listing, to:)
    @listing = listing
    @seller = listing.user
    mail(
      to: to,
      subject: "Pending approval: “#{listing.title}”"
    )
  end

  def smtp_test(to:)
    mail(
      to: to,
      subject: "MagicShire SMTP test",
      body: "If you received this, outbound email is working."
    )
  end
end
