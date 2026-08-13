class ListingMailer < ApplicationMailer
  def approved(listing)
    @listing = listing
    @seller = listing.user
    mail(
      to: @seller.email_address,
      subject: "Your listing is live: “#{listing.title}”"
    )
  end
end
