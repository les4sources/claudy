module Finance
  # Comptabilité > Partages de revenus (issue #247).
  #
  # Un accord par hébergement partagé, et la liste de ses relevés. On ne
  # supprime pas un accord : on le désactive. Des relevés passés le portent, et
  # un trimestre reversé doit rester lisible trois ans plus tard.
  #
  # Écrans React : `Bookkeeping::RevenueShareProps`.
  class RevenueShareAgreementsController < ::InertiaController
    include AccountingReactScreen

    before_action :get_agreement, only: %i[show edit update deactivate reactivate]

    def index
      agreements = RevenueShareAgreement.ordered.includes(:lodging, :revenue_share_statements)
      render inertia: props.index(agreements).merge(guide: guide_props)
    end

    def show
      render inertia: props.agreement(@agreement).merge(guide: guide_props)
    end

    def new
      agreement = RevenueShareAgreement.new(share_percent: 50, period: "quarterly",
                                            starts_on: Date.current.beginning_of_year)
      render inertia: props.form(agreement).merge(guide: guide_props)
    end

    def create
      agreement = RevenueShareAgreement.new(agreement_params)

      if agreement.save
        redirect_to finance_revenue_share_agreement_path(agreement),
                    notice: "Accord de partage créé pour #{agreement.lodging&.name}."
      else
        redirect_to new_finance_revenue_share_agreement_path, inertia: { errors: form_errors(agreement) }
      end
    end

    def edit
      render inertia: props.form(@agreement).merge(guide: guide_props)
    end

    def update
      if @agreement.update(agreement_params)
        redirect_to finance_revenue_share_agreement_path(@agreement), notice: "Accord mis à jour."
      else
        redirect_to edit_finance_revenue_share_agreement_path(@agreement), inertia: { errors: form_errors(@agreement) }
      end
    end

    def deactivate
      @agreement.update(active: false)
      redirect_to finance_revenue_share_agreements_path, notice: "Accord désactivé."
    end

    def reactivate
      @agreement.update(active: true)
      redirect_to finance_revenue_share_agreements_path, notice: "Accord réactivé."
    end

    private

    def props = Bookkeeping::RevenueShareProps.new(view: helpers)

    def get_agreement = @agreement = RevenueShareAgreement.find(params[:id])

    def agreement_params
      params.require(:revenue_share_agreement)
            .permit(:lodging_id, :beneficiary_name, :beneficiary_email, :beneficiary_iban,
                    :beneficiary_third_party_id, :share_percent, :period, :starts_on, :ends_on, :active)
    end
  end
end
