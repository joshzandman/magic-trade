require "test_helper"

# Full workflow: create draft without PayPal → add PayPal on profile → publish draft.
class SellerPaypalWorkflowTest < ActionDispatch::IntegrationTest
  test "adding paypal after saving a draft unlocks publish" do
    user = users(:buyer)
    assert_nil user.paypal_email
    assert_not user.can_sell?

    sign_in_as user

    # 1) Save a draft listing while not set up to sell
    assert_difference "Listing.count", 1 do
      post listings_url, params: {
        listing: {
          title: "Used linking rings",
          description: "Classic set",
          condition: "good",
          price_dollars: "45.00",
          publish: "0",
          photos: [ sample_photo_upload ]
        }
      }
    end

    draft = Listing.order(:id).last
    assert_equal "draft", draft.status
    assert_equal user.id, draft.user_id
    assert_redirected_to listing_url(draft)

    # 2) Edit page still blocks publish (no PayPal)
    get edit_listing_url(draft)
    assert_response :success
    assert_select "button[type=button][disabled]", text: /Publish listing/
    assert_match "PayPal email in Profile", response.body

    # 3) Attempting to publish still fails server-side
    patch listing_url(draft), params: {
      listing: {
        title: draft.title,
        created_by: "Test Creator",
        description: draft.description,
        condition: draft.condition,
        price_dollars: format("%.2f", draft.price_dollars),
        publish: "1",
        tos_accepted: "1"
      }
    }
    assert_response :unprocessable_entity
    assert_equal "draft", draft.reload.status

    # 4) User adds PayPal email on their profile
    patch profile_url, params: {
      user: { paypal_email: "rings-seller@paypal.com" }
    }
    assert_redirected_to profile_url
    user.reload
    assert_equal "rings-seller@paypal.com", user.paypal_email
    assert user.can_sell?

    # 5) Edit page now shows an enabled Publish control (no re-edit required)
    get edit_listing_url(draft)
    assert_response :success
    assert_select "button[type=submit][name='listing[publish]'][value='1']:not([disabled])"
    assert_no_match "PayPal email in Profile", response.body

    # 6) Publish succeeds with unchanged listing details
    patch listing_url(draft), params: {
      listing: {
        title: draft.title,
        created_by: "Test Creator",
        description: draft.description,
        condition: draft.condition,
        price_dollars: format("%.2f", draft.price_dollars),
        publish: "1",
        tos_accepted: "1"
      }
    }
    assert_redirected_to listing_url(draft)
    assert_equal "pending", draft.reload.status
  end
end
