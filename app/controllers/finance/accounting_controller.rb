module Finance
  # La porte de la Comptabilité : « À faire », les files dans l'ordre du circuit
  # (`Bookkeeping::TodoProps`). La situation de chaque structure vit dans la
  # Situation financière (`Finance::SituationController`).
  class AccountingController < ::InertiaController
    include AccountingReactScreen

    # La Comptabilité est aux Administratifs, la Situation financière aux
    # Sourciers (Michael, 2026-11-12). Un Sourcier qui ouvre l'ancienne porte
    # (favori, lien d'un mail) arrive sur la page qui lui est destinée, plutôt
    # que sur « Tu n'as pas accès ».
    prepend_before_action :redirect_to_situation, only: :index

    def index
      render inertia: Bookkeeping::TodoProps.new(view: helpers).index.merge(guide: guide_props)
    end

    private

    def redirect_to_situation
      return if current_user.nil? || current_user.can_read?(:accounting) || !current_user.can_read?(:situation)

      redirect_to finance_situation_path(params.permit(:entity).to_h)
    end
  end
end
