class ListingMailer < ApplicationMailer
  def approved(listing)
    @listing = listing
    @seller = listing.user
    mail(
      to: @seller.email_address,
      subject: "Your listing is live: “#{listing.title}”"
    )
  end

  def rejected(listing, reason: nil)
    @listing = listing
    @seller = listing.user
    @reason = reason.to_s.strip.presence
    mail(
      to: @seller.email_address,
      subject: "Your listing needs changes: “#{listing.title}”"
    )
  end
end
