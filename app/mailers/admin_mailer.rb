class AdminMailer < ApplicationMailer
  def pending_approval(listing, to:)
    @listing = listing
    @seller = listing.user
    mail(
      to: to,
      subject: "Pending approval: “#{listing.title}”"
    )
  end
end
