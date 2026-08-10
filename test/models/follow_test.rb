require "test_helper"

class FollowTest < ActiveSupport::TestCase
  test "cannot follow self" do
    follow = Follow.new(follower: users(:buyer), followed: users(:buyer))
    assert_not follow.valid?
  end

  test "notifies followed user" do
    assert_difference -> { users(:other_seller).notifications.where(kind: "new_follower").count }, 1 do
      Follow.create!(follower: users(:buyer), followed: users(:other_seller))
    end
  end

  test "unique follower followed pair" do
    assert_raises ActiveRecord::RecordInvalid do
      Follow.create!(follower: users(:buyer), followed: users(:seller))
    end
  end
end
