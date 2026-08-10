class OrderMailer < ApplicationMailer
  def order_paid_seller(order)
    @order = order
    @seller = order.seller
    mail(
      to: @seller.email_address,
      subject: "Sold on Magic Trade — order ##{order.id}"
    )
  end
end
