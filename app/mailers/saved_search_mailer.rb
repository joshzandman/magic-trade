class SavedSearchMailer < ApplicationMailer
  def match_found(saved_search, listing)
    @saved_search = saved_search
    @listing = listing
    @user = saved_search.user
    mail(
      to: @user.email_address,
      subject: "ISO match: “#{saved_search.query}” is listed on MagicShire"
    )
  end
end
