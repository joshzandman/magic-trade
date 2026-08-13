module Admin
  class DashboardController < BaseController
    def show
      @stats = {
        total_traded_cents: Order.total_paid_cents,
        paid_orders: Order.paid.count,
        avg_sale_cents: Order.paid.average(:amount_cents)&.to_i || 0,
        users: User.count,
        sellers_ready: User.where.not(paypal_email: [ nil, "" ]).count,
        active_listings: Listing.active.count,
        pending_listings: Listing.pending.count,
        draft_listings: Listing.where(status: "draft").count,
        sold_listings: Listing.where(status: "sold").count,
        wishlists: WishlistItem.count,
        follows: Follow.count
      }

      @pending_listings = Listing.pending.includes(:user).order(updated_at: :desc)
      @open_support_threads = SupportThread.open.with_messages.includes(:user, :support_messages).recent_first.limit(8)
      @open_support_count = SupportThread.open.with_messages.count
      @orders = Order.includes(:listing, :buyer, :seller).newest.limit(12)
      @listings = Listing.includes(:user).order(created_at: :desc).limit(10)
      @users = User.order(created_at: :desc).limit(10)

      @top_sellers = User
        .joins("INNER JOIN orders ON orders.seller_id = users.id AND orders.status = 'paid'")
        .select("users.*, COUNT(orders.id) AS sales_count, COALESCE(SUM(orders.amount_cents), 0) AS revenue_cents")
        .group("users.id")
        .order("revenue_cents DESC")
        .limit(5)

      @recent_signups = User.where("created_at >= ?", 30.days.ago).count
      @paid_last_30_cents = Order.paid.where("paid_at >= ?", 30.days.ago).sum(:amount_cents)
      @paid_last_30_count = Order.paid.where("paid_at >= ?", 30.days.ago).count

      @listing_status_counts = Listing.group(:status).count
      @condition_counts = Listing.active.group(:condition).count
    end
  end
end
