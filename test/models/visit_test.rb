require "test_helper"

class VisitTest < ActiveSupport::TestCase
  test "records one visit per visitor per day" do
    assert Visit.record!(user: users(:buyer))
    assert_not Visit.record!(user: users(:buyer))
    assert Visit.record!(guest_token: "guest-a")
    assert_not Visit.record!(guest_token: "guest-a")

    assert_equal 2, Visit.today_total
    assert_equal 1, Visit.where(kind: "member").count
    assert_equal 1, Visit.where(kind: "guest").count
  end

  test "daily_totals groups members and guests by day" do
    Visit.record!(user: users(:buyer))
    Visit.record!(user: users(:seller))
    Visit.record!(guest_token: "g1")

    today = Visit.daily_totals.first
    assert_equal Date.current, today[:date]
    assert_equal 2, today[:members]
    assert_equal 1, today[:guests]
    assert_equal 3, today[:total]
  end

  test "month_rows groups days under the current month" do
    Visit.record!(user: users(:buyer))
    Visit.record!(guest_token: "g1")

    current = Visit.month_rows.first
    assert current[:current]
    assert_equal Date.current.beginning_of_month, current[:month]
    assert_equal 1, current[:members]
    assert_equal 1, current[:guests]
    assert_equal 2, current[:total]
    assert current[:days].any? { |row| row[:date] == Date.current && row[:total] == 2 }
  end
end
