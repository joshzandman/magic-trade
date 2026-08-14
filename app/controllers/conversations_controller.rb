class ConversationsController < ApplicationController
  before_action :set_conversation, only: %i[show archive unarchive]

  def index
    @archived_view = false
    @conversations = Current.user.active_conversations.includes(:listing, :buyer, :seller, :messages)
    @archived_count = Current.user.archived_conversations.count
  end

  def archived
    @archived_view = true
    @conversations = Current.user.archived_conversations.includes(:listing, :buyer, :seller, :messages)
    render :index
  end

  def show
    @messages = @conversation.messages.includes(:user).order(created_at: :asc)
    @message = @conversation.messages.build
    @conversation.mark_read_for!(Current.user)
  end

  # Compose UI only — does not create a conversation until the first message is sent.
  def new
    @listing = Listing.from_param!(params[:listing_id])
    return unless ensure_can_message_listing!(@listing)

    existing = Conversation.find_for(listing: @listing, buyer: Current.user)
    if existing&.messages&.exists?
      # Do not unarchive here — only a new message brings the thread back to the inbox.
      redirect_to existing
      return
    end

    return unless ensure_messaging_allowed!(@listing)

    # Drop abandoned empty shells from the old click-to-create flow.
    existing&.destroy if existing && existing.messages.none?

    @message = Message.new
  end

  # Creates the conversation only when the first message body is present.
  def create
    @listing = Listing.from_param!(params[:listing_id])
    return unless ensure_can_message_listing!(@listing)
    return unless ensure_messaging_allowed!(@listing)

    body = params.dig(:message, :body).to_s
    @message = Message.new(body: body, user: Current.user)

    if body.strip.blank?
      @message.errors.add(:body, "can't be blank")
      render :new, status: :unprocessable_entity
      return
    end

    conversation = nil
    Conversation.transaction do
      conversation = Conversation.find_or_create_for!(listing: @listing, buyer: Current.user)
      @message.conversation = conversation
      raise ActiveRecord::Rollback unless @message.save
    end

    if @message.persisted?
      redirect_to conversation
    else
      # If create failed after building conversation, clean empty shell.
      if conversation&.persisted? && conversation.messages.none?
        conversation.destroy
      end
      render :new, status: :unprocessable_entity
    end
  rescue ArgumentError, ActiveRecord::RecordInvalid => e
    redirect_to listing_path(@listing), alert: e.message.presence || "Couldn’t start conversation."
  end

  def archive
    @conversation.archive_for!(Current.user)
    redirect_to conversations_path, notice: "Conversation archived."
  end

  def unarchive
    @conversation.unarchive_for!(Current.user)
    redirect_to conversation_path(@conversation), notice: "Conversation restored to inbox."
  end

  private

  def set_conversation
    @conversation = Conversation.for_user(Current.user).find(params[:id])
  end

  def ensure_can_message_listing!(listing)
    buyer_of_listing = Order.exists?(listing_id: listing.id, buyer_id: Current.user.id)
    unless listing.publicly_visible? || listing.owned_by?(Current.user) || Current.user.admin? || buyer_of_listing
      redirect_to listings_path, alert: "That listing isn’t available."
      return false
    end

    if listing.owned_by?(Current.user)
      redirect_to listing, alert: "You can’t message yourself."
      return false
    end

    true
  end

  def ensure_messaging_allowed!(listing)
    if listing.user.inactive? || Current.user.inactive?
      redirect_to listing, alert: "This user is no longer active. You can’t send messages."
      return false
    end

    true
  end
end
