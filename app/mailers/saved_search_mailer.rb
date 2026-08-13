class SavedSearchMailer < ApplicationMailer
  def match_found(saved_search, listing)
    @saved_search = saved_search
    @listing = listing
    @user = saved_search.user
    mail(
      to: @user.email_address,
      subject: "New MagicShire match for “#{saved_search.query}”"
    )
  end
end
