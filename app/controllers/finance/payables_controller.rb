module Finance
  # La file « À payer » (epic #240, phase 4).
  #
  # Une dette validée qui n'apparaît nulle part se paie en retard, ou deux fois.
  # Cet écran répond à UNE question, celle du mercredi matin devant Triodos :
  # qu'est-ce que je vire aujourd'hui, à qui, sur quel compte, avec quelle
  # communication.
  #
  # La file elle-même vit dans `Finance::PayableQueue`, que la trésorerie lit
  # aussi : une seule liste de dettes pour les deux écrans. Écran React ; ce qu'il
  # montre est dit par `Bookkeeping::PayableProps`.
  class PayablesController < ::InertiaController
    include AccountingReactScreen

    def index
      load_entity_filter
      props = Bookkeeping::PayableProps.new(view: helpers, queue: Finance::PayableQueue.new(legal_entity: @entity), entity: @entity)
      render inertia: props.index.merge(entities: entity_segments, guide: guide_props)
    end

    # Le fichier de virements SEPA des dettes cochées (Michael, 2026-11-05),
    # pour l'import de la banque en ligne. Il NE PAIE RIEN : les dettes restent
    # dans la file jusqu'à ce que le relevé ramène les virements et qu'on les
    # rapproche — un lot peut ne jamais être autorisé dans la banque.
    def sepa
      load_entity_filter
      return redirect_to(finance_payables_path, alert: "Choisis d'abord une structure : un fichier par structure.") unless @entity

      file = Finance::SepaCreditTransfer.new(
        legal_entity: @entity,
        debtor_account: Finance::SepaCreditTransfer.debtor_accounts(@entity).find { |a| a.id == params[:cash_account_id].to_i },
        payables: selected_payables,
        execution_date: execution_date
      )
      send_data file.to_xml, filename: file.filename, type: "application/xml", disposition: "attachment"
    rescue Finance::SepaCreditTransfer::Error => e
      redirect_to finance_payables_path(legal_entity_id: @entity.id), alert: e.message
    end

    private

    # Relues dans la file de la structure, jamais d'après le formulaire : une
    # dette soldée entre-temps, ou d'une autre structure, n'y est plus.
    def selected_payables
      keys = Array(params[:payables]).map(&:to_s)
      Finance::PayableQueue.new(legal_entity: @entity).rows.select { |row| keys.include?(Bookkeeping::PayableProps.sepa_key(row)) }
    end

    def execution_date
      Date.iso8601(params[:execution_date].to_s)
    rescue Date::Error
      Date.current
    end
  end
end
