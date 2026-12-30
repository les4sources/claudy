module Finance
  # La balance des tiers (Michael, 2026-10-30) : à une date, le solde de chaque
  # fournisseur ou de chaque client, par structure. Un clic sur un compte
  # ouvre son grand livre, filtré sur ce tiers.
  # Écran React (`app/frontend/pages/finance/third_party_balance/index.tsx`).
  class ThirdPartyBalanceController < ::InertiaController
    include AccountingReactScreen
    open_to_entity_readers :index

    def index
      load_entity_filter
      @as_of = parsed_date(params[:as_of]) || Date.current
      show_settled = params[:settled] == "1"
      @balance = Accounting::ThirdPartyBalance.new(
        side: params[:side], as_of: @as_of, entities: @entity ? [@entity] : @entities.to_a
      )
      unassigned = @balance.unassigned_row

      render inertia: {
        guide: guide_props,
        side: @balance.side,
        sides: side_segments,
        entities: entity_segments,
        entity_name: @entity&.name,
        as_of: @as_of.iso8601,
        as_of_label: long_date(@as_of),
        show_settled: show_settled,
        codes: @balance.accounts.map(&:code),
        owed_cents: @balance.owed_cents,
        advances_cents: @balance.advances_cents,
        open_count: @balance.open_rows.count(&:third_party),
        unassigned: unassigned && { due_cents: unassigned.due_cents, detail: party_detail(unassigned), codes: unassigned.accounts.map(&:code) },
        rows: (show_settled ? @balance.rows : @balance.open_rows).map { |row| row_props(row) },
        total_due_cents: @balance.total_due_cents
      }
    end

    private

    def side_segments
      Accounting::ThirdPartyBalance::SIDES.map do |key, side|
        { label: side[:label], current: @balance.side == key,
          href: finance_third_party_balance_path(request.query_parameters.merge("side" => key).compact_blank) }
      end
    end

    def row_props(row)
      { id: row.third_party&.id, name: row.name,
        accounts: row.accounts.map { |account| { code: account.code, label: account.to_s, url: ledger_url(row, account) } },
        opening_cents: row.opening_due_cents, debit_cents: row.debit_cents, credit_cents: row.credit_cents, due_cents: row.due_cents,
        detail: party_detail(row) }
    end

    # Un tiers, tous ses comptes du côté choisi ; l'écran y ajoute la colonne.
    def party_detail(row)
      amount_detail("ecritures", codes: Accounting::ThirdPartyBalance::SIDES.dig(@balance.side, :prefix), tiers: row.third_party&.id || "aucun",
                                 structures: @balance.entities.map(&:id), du: "exercice", au: @as_of.iso8601,
                                 sens: ("credit" if @balance.due_sign.negative?))
    end

    def ledger_url(row, account)
      finance_ledger_path(general_account_id: account.id, third_party_id: row.third_party&.id || "none", legal_entity_id: @entity&.id,
                          from: @entity ? @balance.period_start(@entity) : @as_of.beginning_of_year, to: @as_of)
    end

    def parsed_date(raw)
      raw.present? ? Date.parse(raw) : nil
    rescue Date::Error
      nil
    end
  end
end
