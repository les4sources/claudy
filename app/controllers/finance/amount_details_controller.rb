module Finance
  # Ce qui compose un montant de la Comptabilité (demande de Gaëlle,
  # 2026-12-29), en JSON pour la fenêtre du composant `Amount`. Lecture seule.
  # Les sortes de détail et leurs filtres : `Bookkeeping::Details`.
  class AmountDetailsController < ::InertiaController
    include AccountingReactScreen

    def show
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
