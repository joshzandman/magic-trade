module Admin
  class CreditIssuancesController < BaseController
    def retry
      credit = CreditIssuance.find(params[:id])
      if credit.issued?
        redirect_to admin_root_path, notice: "Already issued."
        return
      end

      credit.update!(status: "pending", error_message: nil)
      IssueShopifyCreditJob.perform_later(credit.id)
      redirect_to admin_root_path, notice: "Credit issuance re-queued."
    end
  end
end
