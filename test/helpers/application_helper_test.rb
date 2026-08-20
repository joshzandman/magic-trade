require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  test "pretty_time formats like Aug 13th, 10:00pm" do
    time = Time.zone.parse("2026-08-13 22:00:00")
    assert_equal "Aug 13th, 10:00pm CDT", pretty_time(time)
  end

  test "pretty_time uses am and ordinals" do
    time = Time.zone.parse("2026-08-01 04:14:00")
    assert_equal "Aug 1st, 4:14am CDT", pretty_time(time)
  end

  test "pretty_time long format includes the year" do
    time = Time.zone.parse("2026-08-13 16:14:00")
    assert_equal "August 13th, 2026, 4:14pm CDT", pretty_time(time, format: :long)
  end

  test "pretty_time is a dash when blank" do
    assert_equal "—", pretty_time(nil)
  end

  test "pretty_date formats like Aug 13th" do
    time = Time.zone.parse("2026-08-13 16:14:00")
    assert_equal "Aug 13th", pretty_date(time)
  end

  test "pretty_date is a dash when blank" do
    assert_equal "—", pretty_date(nil)
  end

  test "shipping_fee_summary shows the flat fee" do
    listing = listings(:active_wand)
    listing.shipping_dollars = "8.00"
    assert_equal "+ $8.00 shipping", shipping_fee_summary(listing)
  end

  test "shipping_fee_summary shows free shipping" do
    listing = listings(:active_wand)
    listing.free_shipping = true
    assert_equal "Free shipping", shipping_fee_summary(listing)
  end

  test "shipping_fee_summary is blank when shipping is not set" do
    listing = listings(:active_wand)
    assert_nil shipping_fee_summary(listing)
  end

  test "req renders a gold asterisk" do
    html = req
    assert_includes html, "*"
    assert_includes html, "req"
  end

  test "live_event_activity_title drops a leading actor name" do
    seller = users(:seller)
    event = LiveEvent.new(
      kind: "listing",
      title: "#{seller.display_name} listed “Used ebony wand”",
      actor: seller
    )
    assert_equal "listed “Used ebony wand”", live_event_activity_title(event)
    assert_nil live_event_activity_title(LiveEvent.new(kind: "signup", title: "#{seller.display_name} joined", actor: seller))
    assert_equal "Used ebony wand sold", live_event_activity_title(LiveEvent.new(kind: "sale", title: "Used ebony wand sold", actor: users(:buyer)))
  end

  test "profile_sales_count links for the owner" do
    seller = users(:seller)
    Current.session = Session.new(user: seller)
    html = profile_sales_count(seller)
    assert_includes html, sold_path
    assert_includes html, "0 sales"
  end

  test "profile_sales_count is plain text for everyone else" do
    Current.session = Session.new(user: users(:buyer))
    assert_equal "0 sales", profile_sales_count(users(:seller))
  end

  test "profile_active_listings_count links for the owner" do
    seller = users(:seller)
    Current.session = Session.new(user: seller)
    html = profile_active_listings_count(seller, count: 2)
    assert_includes html, my_listings_path
    assert_includes html, "2 active listings"
  end

  test "profile_active_listings_count is plain text for everyone else" do
    Current.session = Session.new(user: users(:buyer))
    assert_equal "2 active listings", profile_active_listings_count(users(:seller), count: 2)
  end

  test "profile_followers_count links for the owner" do
    seller = users(:seller)
    Current.session = Session.new(user: seller)
    html = profile_followers_count(seller)
    assert_includes html, user_followers_path(seller)
    assert_includes html, "1 follower"
  end

  test "profile_followers_count is plain text for everyone else" do
    Current.session = Session.new(user: users(:buyer))
    assert_equal "1 follower", profile_followers_count(users(:seller))
  end

  test "from_profile_back_path uses the profile referer" do
    @request.host = "www.example.com"
    @request.env["HTTP_REFERER"] = "http://www.example.com/#{users(:seller).username}"
    assert_equal user_path(users(:seller)), from_profile_back_path
  end

  test "from_profile_back_path uses the from username param" do
    @request.host = "www.example.com"
    params[:from] = users(:seller).username
    assert_equal user_path(users(:seller)), from_profile_back_path
  end

  test "from_admin_user_back_path uses the admin from param" do
    Current.session = Session.new(user: users(:admin))
    params[:from] = "admin"
    listing = listings(:active_wand)
    assert_equal admin_user_path(listing.user), from_admin_user_back_path(listing)
  end

  test "from_admin_user_back_path uses the admin user referer" do
    Current.session = Session.new(user: users(:admin))
    @request.host = "www.example.com"
    @request.env["HTTP_REFERER"] = "http://www.example.com#{admin_user_path(users(:seller))}"
    assert_equal admin_user_path(users(:seller)), from_admin_user_back_path
  end

  test "from_admin_user_back_path is nil for non-admins" do
    Current.session = Session.new(user: users(:buyer))
    params[:from] = "admin"
    assert_nil from_admin_user_back_path(listings(:active_wand))
  end

  test "browse_listings_path keeps sort from the browse referer" do
    @request.host = "www.example.com"
    @request.env["HTTP_REFERER"] = "http://www.example.com/listings?sort=views_desc"
    assert_equal listings_path(sort: "views_desc"), browse_listings_path
  end

  test "browse_listings_path keeps page from the browse referer" do
    @request.host = "www.example.com"
    @request.env["HTTP_REFERER"] = "http://www.example.com/listings?page=2&category=cards"
    assert_equal listings_path(page: 2, category: "cards"), browse_listings_path
  end

  test "browse_listings_path ignores a non-browse referer" do
    @request.host = "www.example.com"
    @request.env["HTTP_REFERER"] = "http://www.example.com/how-it-works"
    assert_equal listings_path, browse_listings_path
  end

  test "browse_listings_path does not reuse a leftover session category" do
    @request.host = "www.example.com"
    session[:listings_category] = "coins"
    @request.env["HTTP_REFERER"] = "http://www.example.com/listings/used-ebony-wand/edit"
    assert_equal listings_path, browse_listings_path
  end

  test "live_event_href rebuilds allowlisted paths" do
    event = LiveEvent.new(url: "/orders/12")
    assert_equal order_path(12), live_event_href(event)
    assert_nil live_event_href(LiveEvent.new(url: "https://evil.test"))
    assert_nil live_event_href(LiveEvent.new(url: "//evil.test"))
    assert_equal user_path(users(:seller)), live_event_href(LiveEvent.new(url: "/#{users(:seller).username}"))
    assert_equal user_path(users(:seller)), live_event_href(LiveEvent.new(url: "/users/#{users(:seller).id}"))
    listing = listings(:active_wand)
    assert_equal listing_path(listing), live_event_href(LiveEvent.new(url: "/listings/#{listing.id}"))
    assert_equal listing_path(listing), live_event_href(LiveEvent.new(url: "/listings/#{listing.slug}"))
  end
end
