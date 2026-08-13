class OffersController < ApplicationController
  before_action :set_listing, only: :create
  before_action :set_offer, only: %i[show accept decline counter withdraw checkout]
  before_action -> { require_marketplace_region!(:purchase) }, only: %i[create checkout]
  before_action -> { require_marketplace_region!(:sell) }, only: %i[accept decline counter]

  def index
    @filter = params[:filter].to_s == "sent" ? "sent" : "received"
    scope = Offer.for_user(Current.user).includes(:listing, :buyer, :seller).recent_first
    @offers = if @filter == "sent"
      scope.where(buyer_id: Current.user.id)
    else
      scope.where(seller_id: Current.user.id)
    end
  end

  def show
    @ship_to = Listing.normalize_ship_to(request_country_code)
  end

  def create
    unless @listing.accepts_offers?
      redirect_to listing_path(@listing), alert: "This seller isn’t accepting offers."
      return
    end
    if @listing.owned_by?(Current.user)
      redirect_to listing_path(@listing), alert: "You can’t offer on your own listing."
      return
    end

    offer = Offer.new(
      listing: @listing,
      buyer: Current.user,
      seller: @listing.user,
      amount_dollars: params.dig(:offer, :amount_dollars),
      last_offered_by: "buyer",
      status: "pending"
    )

    if offer.save
      Notification.notify!(
        user: @listing.user,
        actor: Current.user,
        kind: "new_offer",
        title: "New offer on “#{@listing.title}”",
        body: "#{Current.user.display_name} offered $#{format("%.2f", offer.amount_dollars)}.",
        url: offer_path(offer),
        notifiable: offer
      )
      LiveEvent.record!(
        kind: "offer",
        title: "Offer on “#{@listing.title}”",
        body: "#{Current.user.display_name} offered $#{format("%.2f", offer.amount_dollars)}",
        url: offer_path(offer),
        actor: Current.user
      )
      redirect_to offer_path(offer), notice: "Offer sent. The seller can accept, decline, or counter."
    else
      redirect_to listing_path(@listing), alert: offer.errors.full_messages.to_sentence.presence || "Couldn’t send offer."
    end
  end

  def accept
    @offer.accept!(Current.user)
    redirect_back_to offer_path(@offer), notice: "Offer accepted. #{Current.user.id == @offer.buyer_id ? "Pay with PayPal to finish." : "The buyer can pay with PayPal now."}"
  rescue ArgumentError => e
    redirect_back_to offer_path(@offer), alert: e.message
  end

  def decline
    @offer.decline!(Current.user)
    redirect_back_to offer_path(@offer), notice: "Offer declined."
  rescue ArgumentError => e
    redirect_back_to offer_path(@offer), alert: e.message
  end

  def withdraw
    @offer.withdraw!(Current.user)
    dest = return_to_location(listing_path(@offer.listing))
    dest = listing_path(@offer.listing) if returning_to_offer?(dest, @offer)
    redirect_to dest, notice: "Offer withdrawn."
  rescue ArgumentError => e
    redirect_back_to offer_path(@offer), alert: e.message
  end

  def counter
    @offer.counter!(Current.user, params.dig(:offer, :amount_dollars))
    redirect_back_to offer_path(@offer), notice: "Counteroffer sent."
  rescue ArgumentError => e
    redirect_back_to offer_path(@offer), alert: e.message
  end

  def checkout
    unless @offer.accepted? && @offer.buyer_id == Current.user.id
      redirect_to offer_path(@offer), alert: "This offer isn’t ready to pay."
      return
    end

    tos = ActiveModel::Type::Boolean.new.cast(params[:tos_accepted])
    result = Orders::CreateCheckout.call(
      listing: @offer.listing,
      buyer: Current.user,
      tos_accepted: tos,
      offer: @offer,
      country_code: request_country_code,
      ship_to: params[:ship_to]
    )
    redirect_to result[:approve_url], allow_other_host: true
  rescue Orders::CreateCheckout::Error => e
    redirect_to offer_path(@offer), alert: e.message
  end

  private

  def set_listing
    @listing = Listing.find(params[:listing_id])
  end

  def set_offer
    @offer = Offer.for_user(Current.user).find(params[:id])
  end
end
