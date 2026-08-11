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

  def create
    listing = Listing.find(params[:listing_id])

    unless listing.publicly_visible? || listing.owned_by?(Current.user) || Current.user.admin?
      redirect_to listings_path, alert: "That listing isn’t available."
      return
    end

    if listing.owned_by?(Current.user)
      redirect_to listing, alert: "You can’t message yourself."
      return
    end

    conversation = Conversation.find_or_create_for!(listing: listing, buyer: Current.user)
    redirect_to conversation
  rescue ActiveRecord::RecordInvalid => e
    redirect_to listing_path(listing), alert: e.record.errors.full_messages.to_sentence.presence || "Couldn’t start conversation."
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
end
