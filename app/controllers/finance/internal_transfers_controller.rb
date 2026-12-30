module Finance
  # Comptabilité › Banque › Virements internes (demande de Gaëlle, 2026-12-29) :
  # quel virement interne n'a pas son retour, donc qui n'a pas remboursé la
  # caisse. Lecture seule, le calcul vit dans `Accounting::InternalTransfers` ;
  # pointer deux lignes ensemble passe par `Finance::LetteringsController`.
  # Écran React (`app/frontend/pages/finance/internal_transfers/index.tsx`).
  class InternalTransfersController < InertiaController
    include AccountingReactScreen

    def index
      entities = LegalEntity.actives.ordered.to_a
      entity = entities.find { |e| e.id == params[:legal_entity_id].to_i } || entities.first
      date = parsed_date(params[:date]) || Date.current
      screen = entity && Bookkeeping::InternalTransferProps.new(view: helpers).index(Accounting::InternalTransfers.new(legal_entity: entity, date: date))

      render inertia: {
        guide: guide_props,
        entities: entities.map { |e| { label: e.name, href: finance_internal_transfers_path(legal_entity_id: e.id, date: date), current: e == entity } },
        dates: dates(entity, date),
        date_label: long_date(date),
        screen: screen,
        point_url: finance_letterings_path
      }
    end

    private

    # Aujourd'hui, et la fin des deux derniers exercices : là où on clôture.
    def dates(entity, date)
      return [] unless entity

      ends = entity.fiscal_years.map(&:ends_on).select { |day| day <= Date.current.end_of_year }.max(2)
      (ends + [Date.current, date]).uniq.sort.map do |day|
        { label: day == Date.current ? "Aujourd'hui" : long_date(day),
          href: finance_internal_transfers_path(legal_entity_id: entity.id, date: day), current: day == date }
      end
    end

    def parsed_date(raw)
      raw.present? ? Date.parse(raw.to_s) : nil
    rescue Date::Error
      nil
    end
  end
end
