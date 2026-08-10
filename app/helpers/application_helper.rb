module ApplicationHelper
  def condition_badge_class(condition)
    case condition
    when "like_new" then "badge-success"
    when "good" then "badge-gold"
    when "poor" then "badge-warn"
    else "badge-muted"
    end
  end

  def status_badge_class(status)
    case status.to_s
    when "active", "paid", "issued" then "badge-success"
    when "pending_payment", "pending", "reserved", "draft" then "badge-warn"
    when "sold" then "badge-gold"
    when "failed", "cancelled", "disputed", "removed" then "badge-muted"
    else "badge-muted"
    end
  end

  def money(cents_or_dollars, currency: "USD")
    if cents_or_dollars.is_a?(Integer) && cents_or_dollars > 1000
      # treat large ints carefully — prefer explicit dollars in callers
    end
    amount = cents_or_dollars.is_a?(Numeric) ? cents_or_dollars : 0
    "$#{number_with_precision(amount, precision: 2)}"
  end
end
