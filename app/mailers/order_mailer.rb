class OrderMailer < ApplicationMailer
  def order_paid_seller(order)
    @order = order
    @seller = order.seller
    mail(
      to: @seller.email_address,
      subject: "Sold on MagicShire — order ##{order.id}"
    )
  end

  def review_request(order)
    @order = order
    @buyer = order.buyer
    @seller = order.seller
    mail(
      to: @buyer.email_address,
      subject: "Please leave a review for “#{order.listing.title}”"
    )
  end

  def order_shipped_buyer(order)
    @order = order
    @buyer = order.buyer
    @seller = order.seller
    mail(
      to: @buyer.email_address,
      subject: "Your MagicShire order shipped — ##{order.id}"
    )
  end
end
