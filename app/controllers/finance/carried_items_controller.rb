module Finance
  # Comptabilité › Clôture › Montants reportés (demande de Gaëlle, 2026-12-30) :
  # ce que l'année d'avant a laissé sur les comptes 490 à 493 et 404, et le
  # mouvement du même montant dans l'exercice, à solder d'un clic. Le calcul
  # vit dans `Accounting::CarriedItems`, le geste dans
  # `Accounting::SettleCarriedItem`. Écran React
  # (`app/frontend/pages/finance/carried_items/index.tsx`).
  class CarriedItemsController < ::InertiaController
    include AccountingReactScreen

    def index
      load_entity_filter
      @entity ||= @entities.first
      years = @entity ? @entity.fiscal_years.sort_by(&:starts_on).reverse : []
      year = years.find { |y| y.starts_on.year == params[:annee].to_i } || (@entity && Accounting::CarriedItems.default_year(@entity))

      render inertia: {
        guide: guide_props,
        entities: entity_segments(all: false, drop: [:annee]),
        years: years.map { |y| { label: y.label, href: finance_carried_items_path(legal_entity_id: @entity.id, annee: y.label), current: y == year } },
        year: year && { label: year.label, closed: year.closed? },
        accounts: year ? Bookkeeping::CarriedItemsProps.new(year, view: helpers).accounts : []
      }
    end

    def settle
      year = FiscalYear.find(params[:fiscal_year_id])
      settled = Accounting::SettleCarriedItem.new(
        fiscal_year: year, account_id: params[:account_id], line_id: params[:line_id],
        cash_entry_id: params[:cash_entry_id], journal_line_id: params[:journal_line_id], user: current_user
      ).run!
      redirect_to finance_carried_items_path(legal_entity_id: year.legal_entity_id, annee: year.label), notice: notice_for(settled)
    rescue Accounting::SettleCarriedItem::Refused => e
      redirect_to finance_carried_items_path(legal_entity_id: year.legal_entity_id, annee: year.label), alert: e.message
    end

    private

    def notice_for(settled)
      case settled
      when CashEntry then "Montant soldé : la ligne du #{long_date(settled.entry_date)} est affectée et comptabilisée."
      else "Montant soldé : la ligne du #{long_date(settled.journal_entry.entry_date)} est passée au #{settled.general_account.code}."
      end
    end
  end
end
