require "test_helper"

class Admin::SupportThreadsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @buyer = users(:buyer)
    @admin = users(:admin)
    @thread = SupportThread.find_or_create_for!(@buyer)
    SupportMessage.create!(support_thread: @thread, user: @buyer, body: "Order #12 never shipped")
  end

  test "guest redirected" do
    get admin_support_threads_url
    assert_redirected_to new_session_url
  end

  test "member forbidden" do
    sign_in_as @buyer
    get admin_support_threads_url
    assert_redirected_to root_url
  end

  test "admin can list and open a thread" do
    sign_in_as @admin
    get admin_support_threads_url
    assert_response :success
    assert_match @buyer.display_name, response.body
    assert_match "Order #12 never shipped", response.body

    get admin_support_thread_url(@thread)
    assert_response :success
    assert_match "Mark closed", response.body
    assert_match "Order #12 never shipped", response.body
  end

  test "admin can reply" do
    sign_in_as @admin

    assert_difference "SupportMessage.count", 1 do
      post admin_support_thread_messages_url(@thread), params: {
        support_message: { body: "Checking with the seller now." }
      }
    end

    assert_redirected_to admin_support_thread_url(@thread)
    assert @buyer.notifications.where(kind: "support_message").exists?
  end

  test "admin can mark a chat done" do
    sign_in_as @admin
    post resolve_admin_support_thread_url(@thread)

    assert_redirected_to admin_support_thread_url(@thread)
    assert @thread.reload.done?
    assert_equal @admin, @thread.resolved_by
  end

  test "replying to a done chat immediately shows Open" do
    @thread.resolve!(@admin)
    sign_in_as @admin

    post admin_support_thread_messages_url(@thread),
         params: { support_message: { body: "Looking into this now." } },
         as: :turbo_stream

    assert_response :success
    assert @thread.reload.open?
    assert_match "Open", response.body
    assert_match "Mark closed", response.body
    assert_no_match "This chat is closed", response.body
  end

  test "dashboard shows open support chats" do
    sign_in_as @admin
    get admin_root_url
    assert_response :success
    assert_match "Customer service", response.body
    assert_match @buyer.display_name, response.body
  end
end
