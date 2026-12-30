module Finance
  # Ce qui compose un montant de la Comptabilité (demande de Gaëlle,
  # 2026-12-29), en JSON pour la fenêtre du composant `Amount`. Lecture seule.
  # Les sortes de détail et leurs filtres : `Bookkeeping::Details`.
  class AmountDetailsController < ::InertiaController
    include AccountingReactScreen
    open_to_entity_readers :show, :entry

    # Les sortes de détail que borne `Accounting::EntityScope` ; les autres
    # (séjours, paiements, Stripe, TVA) lisent des modèles sans structure.
    ENTITY_READER_KINDS = %w[ecritures tresorerie].freeze

    def show
      raise ActiveRecord::RecordNotFound if entity_reader? && ENTITY_READER_KINDS.exclude?(params[:kind])

      detail = Bookkeeping::Details.build(params[:kind], request.query_parameters, view: helpers)
      render json: camelized(detail: detail.to_h)
    end

    # L'écriture d'une ligne, lue dans la même fenêtre.
    def entry
      entry = JournalEntry.includes(Bookkeeping::JournalEntryProps::INCLUDES).find(params[:id])
      render json: camelized(entry: Bookkeeping::JournalEntryProps.new(view: helpers).sheet(entry))
    end

    private

    def camelized(props) = InertiaRails.configuration.prop_transformer(props: props)
  end
end
