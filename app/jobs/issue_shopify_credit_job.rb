class IssueShopifyCreditJob < ApplicationJob
  queue_as :default

  retry_on Shopify::CreateGiftCard::Error, wait: :polynomially_longer, attempts: 5

  def perform(credit_issuance_id)
    credit = CreditIssuance.find(credit_issuance_id)
    return if credit.issued?

    result = Shopify::CreateGiftCard.call(credit)

    credit.update!(
      status: "issued",
      shopify_gift_card_id: result.gift_card_id,
      shopify_last_characters: result.last_characters,
      shopify_payload: result.raw,
      issued_at: Time.current,
      error_message: nil
    )

    OrderMailer.credit_issued(credit).deliver_later
  rescue Shopify::CreateGiftCard::Error => e
    credit.update!(status: "failed", error_message: e.message, shopify_payload: e.body)
    raise
  end
end
