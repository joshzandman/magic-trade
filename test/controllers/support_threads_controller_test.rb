require "test_helper"

class SupportThreadsControllerTest < ActionDispatch::IntegrationTest
  test "guest is sent to sign in" do
    get support_url
    assert_redirected_to new_session_url
  end

  test "member can open support page" do
    sign_in_as users(:buyer)
    get support_url
    assert_response :success
    assert_match "MagicShire support", response.body
    assert_match "How can we help", response.body
  end

  test "opening support removes support reply alerts" do
    buyer = users(:buyer)
    thread = SupportThread.find_or_create_for!(buyer)
    SupportMessage.create!(support_thread: thread, user: buyer, body: "Need help")
    SupportMessage.create!(support_thread: thread, user: users(:admin), body: "We can help")
    assert buyer.notifications.where(kind: "support_message").exists?

    sign_in_as buyer
    get support_url
    assert_response :success
    assert_equal 0, buyer.notifications.where(kind: "support_message").count
  end

  test "admin is sent to the inbox" do
    sign_in_as users(:admin)
    get support_url
    assert_redirected_to admin_support_threads_url
  end

  test "guest home page shows the chat bubble and sign-in prompt" do
    get root_url
    assert_response :success
    assert_match "Customer service", response.body
    assert_match "Sign in to send a message", response.body
  end

  test "signed-in member sees compose in the bubble" do
    sign_in_as users(:buyer)
    get root_url
    assert_response :success
    assert_match "Write a message", response.body
    assert_match "Send us a message", response.body
    assert_no_match "has joined the chat", response.body
    assert_match "value=\"Send\"", response.body
    assert_no_match "value=\"Reply\"", response.body
  end

  test "compose button says Reply after a message exists" do
    buyer = users(:buyer)
    thread = SupportThread.find_or_create_for!(buyer)
    SupportMessage.create!(support_thread: thread, user: buyer, body: "Need help with an order")

    sign_in_as buyer
    get root_url
    assert_response :success
    assert_match "value=\"Reply\"", response.body

    get support_url
    assert_response :success
    assert_match "value=\"Reply\"", response.body
  end

  test "bubble subtitle names the admin after they reply" do
    buyer = users(:buyer)
    thread = SupportThread.find_or_create_for!(buyer)
    SupportMessage.create!(support_thread: thread, user: buyer, body: "Need help")
    SupportMessage.create!(support_thread: thread, user: users(:admin), body: "On it")

    sign_in_as buyer
    get root_url
    assert_response :success
    assert_match "Support has joined the chat", response.body
    assert_no_match "Send us a message", response.body
  end

  test "closed chat bubble subtitle is Send us a message" do
    buyer = users(:buyer)
    thread = SupportThread.find_or_create_for!(buyer)
    SupportMessage.create!(support_thread: thread, user: buyer, body: "Need help")
    SupportMessage.create!(support_thread: thread, user: users(:admin), body: "On it")
    thread.resolve!(users(:admin))

    sign_in_as buyer
    get root_url
    assert_response :success
    assert_match "Send us a message", response.body
    assert_no_match "has joined the chat", response.body
  end

  test "member messages show sent until an admin reads them" do
    buyer = users(:buyer)
    thread = SupportThread.find_or_create_for!(buyer)
    SupportMessage.create!(support_thread: thread, user: buyer, body: "Need help with an order")

    sign_in_as buyer
    get support_url
    assert_response :success
    assert_match ">sent<", response.body
    assert_no_match ">read<", response.body
    assert_match "#{Time.zone.today.strftime("%b")} #{Time.zone.today.day.ordinalize}", response.body
    time_label = I18n.l(thread.support_messages.last.created_at, format: :short).squeeze(" ").strip
    assert_no_match time_label, response.body

    thread.mark_read_for_admins!
    get support_url
    assert_response :success
    assert_match ">read<", response.body
  end

  test "only the last member message shows a receipt" do
    buyer = users(:buyer)
    thread = SupportThread.find_or_create_for!(buyer)
    SupportMessage.create!(support_thread: thread, user: buyer, body: "First question")
    SupportMessage.create!(support_thread: thread, user: buyer, body: "And another thing")

    sign_in_as buyer
    get support_url
    assert_response :success
    assert_equal 1, response.body.scan(">sent<").size
    assert_match "And another thing", response.body
  end

  test "staff replies show a read receipt after the member opens support" do
    buyer = users(:buyer)
    thread = SupportThread.find_or_create_for!(buyer)
    SupportMessage.create!(support_thread: thread, user: buyer, body: "Need help")
    reply = SupportMessage.create!(support_thread: thread, user: users(:admin), body: "On it")
    thread.update_column(:user_last_read_at, nil)
    assert_equal "sent", reply.reload.receipt_label

    sign_in_as buyer
    get support_url
    assert_response :success
    assert_equal "read", reply.reload.receipt_label
    assert_match ">read<", response.body
  end

  test "done chat shows a close note in the member window" do
    buyer = users(:buyer)
    thread = SupportThread.find_or_create_for!(buyer)
    SupportMessage.create!(support_thread: thread, user: buyer, body: "Need help with an order")
    thread.resolve!(users(:admin))

    sign_in_as buyer
    get root_url
    assert_response :success
    assert_match "This chat is closed", response.body
    assert_match "Reply to open it back up", response.body

    get support_url
    assert_response :success
    assert_match "This chat is closed", response.body
    assert_match "Reply to open it back up", response.body
  end
end
