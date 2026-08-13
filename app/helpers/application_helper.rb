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
    when "open", "draft", "pending" then "badge-warn"
    when "sold", "shipped" then "badge-gold"
    when "failed", "cancelled", "disputed", "removed", "refunded" then "badge-muted"
    else "badge-muted"
    end
  end

  def money(amount, precision: 2)
    "$#{number_with_precision(amount.to_f, precision: precision)}"
  end

  # Compact local time, e.g. "Aug 13, 4:14 pm"
  def pretty_time(time, format: :short)
    return "—" if time.blank?

    I18n.l(time, format: format).squeeze(" ").strip
  end

  # Renders filled/empty stars for a 1–5 rating (or average).
  def star_rating(score, size: :md)
    return "".html_safe if score.blank?

    filled = score.to_f.round.clamp(1, 5)
    empty = 5 - filled
    text_size = size == :sm ? "text-sm" : "text-lg"

    content_tag(
      :span,
      class: "inline-flex items-center gap-0.5 #{text_size} leading-none text-gold-500",
      aria: { label: "#{number_with_precision(score, precision: 1)} out of 5 stars" }
    ) do
      safe_join(
        Array.new(filled) { "★" } +
        Array.new(empty) { content_tag(:span, "★", class: "text-ink-200") }
      )
    end
  end
end
