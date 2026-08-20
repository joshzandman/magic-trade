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
    when "active", "paid", "done", "accepted" then "badge-success"
    when "open", "draft", "pending" then "badge-warn"
    when "sold", "shipped" then "badge-gold"
    when "failed", "cancelled", "disputed", "removed", "refunded", "declined", "withdrawn" then "badge-muted"
    else "badge-muted"
    end
  end

  def money(amount, precision: 2)
    "$#{number_with_precision(amount.to_f, precision: precision)}"
  end

  def shipping_fee_summary(listing)
    return if listing.blank?
    return "Free shipping" if listing.free_shipping?
    return unless listing.charged_shipping?

    "+ $#{number_with_precision(listing.shipping_dollars, precision: 2)} shipping"
  end

  def show_support_widget?
    !content_for?(:hide_support_widget)
  end

  def venmo_tip_url
    "https://venmo.com/u/joshzandman"
  end

  def from_my_listings?
    params[:from].to_s == "mine" || request.referer.to_s.include?("/my_listings")
  end

  def from_admin_user_back_path(listing = nil)
    return unless Current.user&.admin?

    if params[:from].to_s == "admin"
      user = listing&.user
      return admin_user_path(user) if user
    end

    admin_user_from_referer
  end

  def from_profile_back_path
    username = params[:from].to_s
    if username.present? && username != "mine" && username != "admin"
      user = User.find_by(username: username)
      return user_path(user) if user
    end

    profile_user_from_referer
  end

  def profile_user_from_referer
    raw = request.referer
    return if raw.blank?

    uri = URI.parse(raw.to_s)
    return if uri.host.present? && uri.host != request.host

    username = uri.path.to_s.delete_prefix("/")
    return if username.blank? || username.include?("/")
    return unless username.match?(User::USERNAME_ROUTE)

    user = User.find_by(username: username)
    user_path(user) if user
  rescue URI::InvalidURIError
    nil
  end

  def admin_user_from_referer
    raw = request.referer
    return if raw.blank?

    uri = URI.parse(raw.to_s)
    return if uri.host.present? && uri.host != request.host
    param = uri.path.to_s[%r{\A/admin/users/([^/]+)\z}, 1]
    return if param.blank?

    user = if param.match?(/\A\d+\z/)
      User.find_by(id: param) || User.find_by(username: param)
    else
      User.find_by(username: param.downcase)
    end
    admin_user_path(user) if user
  rescue URI::InvalidURIError
    nil
  end

  def browse_listings_path
    listings_path(browse_return_params)
  end

  def listings_filter_params(page: :current, sort: :current, category: :current)
    sort_val = sort == :current ? @sort.to_s : sort.to_s
    category_val = category == :current ? @category.to_s : category.to_s
    page_val = page == :current ? @page : page

    opts = {}
    opts[:sort] = sort_val if Listing::SORTS.key?(sort_val) && sort_val != "latest"
    opts[:category] = category_val if Listing::CATEGORIES.key?(category_val)
    n = page_val.to_i
    opts[:page] = n if n > 1
    opts
  end

  def browse_return_params
    browse_params_from_referer || {}
  end

  def browse_params_from_referer
    raw = request.referer
    return if raw.blank?

    uri = URI.parse(raw.to_s)
    return if uri.host.present? && uri.host != request.host
    return unless uri.path == listings_path

    query = Rack::Utils.parse_nested_query(uri.query.to_s)
    opts = {}
    sort = query["sort"].to_s
    opts[:sort] = sort if Listing::SORTS.key?(sort) && sort != "latest"
    category = query["category"].to_s
    opts[:category] = category if Listing::CATEGORIES.key?(category)
    page = query["page"].to_i
    opts[:page] = page if page > 1
    opts
  rescue URI::InvalidURIError
    nil
  end

  def my_listing_state_label(listing)
    case listing.status
    when "active" then "Published"
    when "pending" then "Pending approval"
    when "draft" then "Draft"
    when "sold" then "Sold"
    when "removed" then "Removed"
    else listing.status.to_s.humanize
    end
  end

  def order_state_label(order)
    if order.refunded?
      "Refunded"
    elsif order.shipped?
      "Shipped"
    elsif order.paid?
      "Paid"
    else
      order.status.to_s.humanize
    end
  end

  def orders_empty_title(kind, filter, query)
    return "No orders match “#{query}”" if query.present?

    case filter
    when "paid" then kind == :sold ? "No paid sales" : "No paid purchases"
    when "refunded" then "No refunded orders"
    when "to_ship" then "Nothing waiting to ship"
    when "shipped" then "No shipped orders"
    else kind == :sold ? "No sales yet" : "No purchases yet"
    end
  end

  def my_listings_empty_title(filter, query)
    return "No listings match “#{query}”" if query.present?

    case filter
    when "live" then "No live listings"
    when "pending" then "No listings pending approval"
    when "drafts" then "No drafts"
    when "sold" then "No sold listings"
    when "removed" then "No removed listings"
    else "No listings yet"
    end
  end

  def open_support_threads_count
    return 0 unless Current.user&.admin?

    SupportThread.open.with_messages.count
  end

  def pending_listings_count
    return 0 unless Current.user&.admin?

    Listing.pending.count
  end

  def req
    tag.span "*", class: "req", "aria-hidden": true
  end

  def profile_sales_count(user, wording: "sale")
    label = pluralize(user.completed_sales_count, wording)
    return label unless Current.user&.id == user.id

    link_to label, sold_path,
          class: "font-medium text-ink-700 underline decoration-ink-200 underline-offset-2 hover:text-ink-950"
  end

  def profile_active_listings_count(user, count: nil)
    label = pluralize(count || user.listings.active.count, "active listing")
    return label unless Current.user&.id == user.id

    link_to label, my_listings_path,
          class: "font-medium text-ink-700 underline decoration-ink-200 underline-offset-2 hover:text-ink-950"
  end

  def profile_followers_count(user)
    label = pluralize(user.followers.count, "follower")
    return label unless Current.user&.id == user.id

    link_to label, user_followers_path(user),
          class: "font-medium text-ink-700 underline decoration-ink-200 underline-offset-2 hover:text-ink-950"
  end

  def user_initials(user)
    letters = [ user.first_name, user.last_name ].filter_map { |part| part.to_s.strip.first&.upcase }
    return letters.join if letters.any?

    user.display_name.to_s.gsub(/[^A-Za-z0-9]/, "").first(2).upcase.presence || "?"
  end

  def profile_field_unchanged?(user, *attrs)
    attrs.all? { |attr| user.public_send(attr).to_s == user.attribute_in_database(attr).to_s }
  end

  def money_field(form, method, **options)
    extra_style = options.delete(:style)
    extra_data = options.delete(:data) || {}
    extra_controller = extra_data.delete(:controller)
    options.delete(:step)
    options.delete(:min)
    options.delete(:max)

    tag.div(style: "position:relative") do
      prefix = tag.span(
        "$",
        "aria-hidden": true,
        style: "position:absolute;left:0.875rem;top:50%;transform:translateY(-50%);pointer-events:none;z-index:1;color:var(--color-ink-500);font-size:0.875rem;"
      )
      field = form.text_field(
        method,
        **options,
        class: "input money-input",
        inputmode: "decimal",
        autocomplete: "off",
        pattern: "[0-9]*[.]?[0-9]{0,2}",
        data: extra_data.merge(
          controller: [ extra_controller, "money-field" ].compact.join(" ")
        ),
        style: [ "padding-left:1.75rem;", extra_style ].compact.join
      )
      prefix + field
    end
  end

  # Compact local time, e.g. "Aug 13th, 10:00pm"
  # Rebuilds a Live event link from an allowlisted path so the href is a
  # route helper, not a stored model attribute (Brakeman LinkToHref).
  def live_event_activity_title(event)
    title = event.title.to_s
    name = event.actor&.display_name.to_s
    return title if name.blank?
    return if event.kind == "signup"

    rest = title.delete_prefix(name).strip
    rest.present? && rest != title ? rest : title
  end

  def live_event_href(event)
    path = event.url.to_s
    case path
    when %r{\A/orders/(\d+)\z}
      order_path(Regexp.last_match(1))
    when %r{\A/listings/(\d+)\z}
      found = Listing.find_by(id: Regexp.last_match(1))
      listing_path(found) if found
    when %r{\A/listings/([a-z0-9]+(?:-[a-z0-9]+)*)\z}
      found = Listing.find_by(slug: Regexp.last_match(1))
      listing_path(found) if found
    when %r{\A/offers/(\d+)\z}
      offer_path(Regexp.last_match(1))
    when %r{\A/admin/users/(\d+)\z}
      admin_user_path(Regexp.last_match(1))
    when %r{\A/users/(\d+)\z}
      found = User.find_by(id: Regexp.last_match(1))
      user_path(found) if found
    when %r{\A/([a-z][a-z0-9\-]{0,29})\z}
      name = Regexp.last_match(1)
      user_path(name) if User.exists?(username: name)
    end
  end

  APP_TIME_ZONE = ActiveSupport::TimeZone["Central Time (US & Canada)"]

  def pretty_time(time, format: :short)
    return "—" if time.blank?

    time = time.in_time_zone(APP_TIME_ZONE)
    clock = "#{time.strftime("%-l:%M%P")} #{time.strftime("%Z")}"
    day = time.day.ordinalize
    label = if format == :long
      "#{time.strftime("%B")} #{day}, #{time.year}, #{clock}"
    else
      "#{time.strftime("%b")} #{day}, #{clock}"
    end
    label.squeeze(" ").strip
  end

  # Date only, e.g. "Aug 13th"
  def pretty_date(time)
    return "—" if time.blank?

    date = time.in_time_zone(APP_TIME_ZONE).to_date
    "#{date.strftime("%b")} #{date.day.ordinalize}"
  end

  # Renders filled/empty stars for a 1–5 rating (or average).
  def star_rating(score, size: :md)
    return "".html_safe if score.blank?

    filled = score.to_f.round.clamp(1, 5)
    empty = 5 - filled
    text_size = { xs: "text-xs", sm: "text-sm" }.fetch(size, "text-lg")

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
