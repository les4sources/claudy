module Stays
  # Répondre à une demande : la pré-confirmer en demandant un acompte
  # (`stays/pre_confirm`) ou la refuser avec un motif (`stays/refuse`).
  class DecisionProps
    def initialize(stay:, view:)
      @stay = stay.decorate
      @view = view
    end

    def pre_confirm
      suggested = PreConfirmer.suggested_amount_cents(stay.object)
      { stay: summary, suggested_cents: (suggested if suggested.positive?),
        rate_percent: (Pricing::Catalog.default_deposit_rate * 100).round,
        urls: urls(view.pre_confirm_stay_path(stay)) }
    end

    # Un client sans adresse, ou un fourre-tout : aucun email ne partira.
    def refuse
      customer = stay.customer
      { stay: summary, reachable: customer&.email.present? && !customer.catch_all?, urls: urls(view.refuse_stay_path(stay)) }
    end

    private

    attr_reader :stay, :view

    def summary
      { id: stay.id, name: stay.display_name.presence || "Sans client", email: stay.customer&.email.presence, dates: stay.date_range,
        status: stay.status_pill, total_cents: stay.total_amount_cents.to_i, due_cents: stay.balance_due_cents.to_i }
    end

    def urls(submit) = { index: view.stays_path, stay: view.stay_path(stay), submit: submit }
  end
end
