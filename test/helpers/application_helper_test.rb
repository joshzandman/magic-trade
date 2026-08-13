require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  test "pretty_time formats like Aug 13, 4:14" do
    time = Time.zone.parse("2026-08-13 04:14:00")
    assert_equal "Aug 13, 4:14", pretty_time(time)
  end

  test "pretty_time long format includes the year" do
    time = Time.zone.parse("2026-08-13 16:14:00")
    assert_equal "August 13, 2026, 4:14", pretty_time(time, format: :long)
  end

  test "pretty_time is a dash when blank" do
    assert_equal "—", pretty_time(nil)
  end
end
