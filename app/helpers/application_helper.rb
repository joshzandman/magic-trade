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
    when "active", "paid" then "badge-success"
    when "open", "draft" then "badge-warn"
    when "sold" then "badge-gold"
    when "failed", "cancelled", "disputed", "removed" then "badge-muted"
    else "badge-muted"
    end
  end

  def money(amount, precision: 2)
    "$#{number_with_precision(amount.to_f, precision: precision)}"
  end
end
