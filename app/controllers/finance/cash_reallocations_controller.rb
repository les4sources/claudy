module Finance
  # Modifier la ventilation d'une ligne déjà affectée (Michael, 2026-10-19).
  #
  # Toutes les parts de la ligne sur un écran : on change un compte, un pôle,
  # une entité, un montant, on ajoute ou on retire une part, et on enregistre
  # une fois. Le travail se fait dans `Finance::ReallocateCashEntry` : la
  # contre-passation d'une ligne comptabilisée, puis sa nouvelle passation.
  # Écran React ; les données viennent de `Bookkeeping::ReallocationProps`.
  class CashReallocationsController < ::InertiaController
    include AccountingReactScreen

    before_action :get_entry

    def edit
      render inertia: { guide: guide_props, **Bookkeeping::ReallocationProps.new(@entry, view: helpers).to_h }
    end

    def update
      resultat = Finance::ReallocateCashEntry.new(cash_entry: @entry, parts: parts_params,
                                                  whodunnit: current_user&.email).run!
      redirect_to finance_cash_entry_path(@entry), notice: message(resultat)
    rescue Finance::ReallocateCashEntry::Refused, Accounting::PostDocument::MissingFiscalYear,
           Accounting::PostCashEntry::TooManyEntities, Accounting::PostCashEntry::NotPostable => e
      # Ce qu'on vient de saisir reste à l'écran, avec la raison du refus :
      # tout retaper pour une part de travers décourage la correction.
      redirect_to edit_finance_cash_entry_reallocation_path(@entry), inertia: { errors: { base: e.message } }
    end

    private

    def get_entry = @entry = CashEntry.find(params[:cash_entry_id])

    def message(resultat)
      return "Rien n'a changé." unless resultat.changed

      debut = resultat.was_posted ? "Ventilation modifiée : l'ancienne écriture est contre-passée" : "Ventilation modifiée"
      if resultat.posted
        resultat.was_posted ? "#{debut}, la nouvelle est au grand livre." : "#{debut} et ligne comptabilisée."
      elsif resultat.remaining_cents == @entry.amount_cents
        "#{debut}. Plus rien n'est affecté : la ligne retourne dans « À affecter »."
      else
        "#{debut}. Il reste #{Money.new(resultat.remaining_cents, 'EUR').format} à affecter."
      end
    end

    # Les parts arrivent sous `parts[clé]`, dans l'ordre de l'écran ; une part
    # existante porte son `id`. Une part ajoutée puis laissée vide (ni compte
    # ni montant) n'est pas une part.
    def parts_params
      brutes = params[:parts].respond_to?(:values) ? params[:parts].values : []
      brutes.map { |part| part_attributes(part) }
            .reject { |part| part[:id].blank? && part[:general_account_id].blank? && part[:amount_cents].nil? }
    end

    def part_attributes(part)
      permitted = part.permit(:id, :general_account_id, :team_id, :legal_entity_id, :amount)
      amount = permitted.delete(:amount)
      permitted[:amount_cents] = amount.present? ? Monetize.parse(amount.to_s).cents : nil
      permitted[:team_id] = permitted[:team_id].presence
      permitted.to_h.symbolize_keys
    end
  end
end
