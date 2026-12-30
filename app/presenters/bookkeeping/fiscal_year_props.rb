module Bookkeeping
  # Les exercices et leur clôture. Un exercice se clôture dans l'ordre, et seul
  # le dernier clôturé d'une structure se rouvre.
  class FiscalYearProps < BaseProps
    def index(entity:)
      years = FiscalYear.includes(:legal_entity, :journal_entries).ordered
      years = years.where(legal_entity_id: entity.id) if entity
      reopenable = reopenable_ids
      { years: years.map { |year| row(year, reopenable: reopenable.include?(year.id)) }, entity_name: entity&.name, new_url: view.new_finance_fiscal_year_path }
    end

    def form(year)
      {
        year: { legal_entity_id: field(year.legal_entity_id), starts_on: field(year.starts_on), ends_on: field(year.ends_on) },
        title: (title(year) if year.persisted?),
        entities: records(LegalEntity.ordered),
        urls: { index: view.finance_fiscal_years_path, update: (view.finance_fiscal_year_path(year) if year.persisted?) }
      }
    end

    # L'aperçu de la clôture, tel que `Accounting::CloseFiscalYear` le calcule.
    def closing(service)
      preview = service.preview
      year = service.fiscal_year
      with_opening = service.opening != "none"
      {
        year: { label: year.label, entity_name: year.legal_entity.name, ends_on: long_date(year.ends_on), entries: year.journal_entries.count },
        result_cents: preview.result_cents,
        result_detail: result_detail(year, "credit"),
        next_year: { label: preview.next_year_label, exists: preview.next_year_exists, has_opening: preview.existing_opening },
        blockers: preview.blockers,
        warnings: preview.warnings,
        opening: service.opening,
        modes: modes(service),
        appropriation: preview.appropriation.map { |line| account(line.account).merge(debit_cents: line.debit_cents, credit_cents: line.credit_cents, created: line.account.new_record?,
                                                                                 detail: result_detail(year, ("credit" if preview.profit?))) },
        opening_lines: with_opening ? opening_rows(preview) : [],
        opening_count: with_opening ? preview.opening_lines.size : 0,
        opening_debit_cents: preview.opening_debit_cents,
        opening_credit_cents: preview.opening_credit_cents,
        urls: { index: view.finance_fiscal_years_path, close: (view.close_finance_fiscal_year_path(year) if preview.closable?),
                annual_accounts: view.finance_annual_accounts_path(fiscal_year_id: year.id),
                internal_transfers: (view.finance_internal_transfers_path(legal_entity_id: year.legal_entity_id, date: year.ends_on) if open_transfers?(preview)) }
      }
    end

    private

    def open_transfers?(preview)
      preview.opening_lines.any? { |line| line.account.code.start_with?(Accounting::InternalTransfers::PREFIX) }
    end

    # Le seul exercice que chaque structure peut rouvrir : son dernier clôturé.
    def reopenable_ids
      FiscalYear.where(status: "closed").group_by(&:legal_entity_id).values.map { |years| years.max_by(&:starts_on).id }
    end

    def row(year, reopenable:)
      entries = year.journal_entries.size
      {
        id: year.id, label: year.label, entity_name: year.legal_entity.name, starts_on: long_date(year.starts_on), ends_on: long_date(year.ends_on),
        closed: year.closed?, status_label: year.status_label, entries: entries,
        urls: {
          annual_accounts: view.finance_annual_accounts_path(fiscal_year_id: year.id),
          edit: (view.edit_finance_fiscal_year_path(year) unless year.closed?),
          closing: (view.closing_finance_fiscal_year_path(year) unless year.closed?),
          reopen: (view.reopen_finance_fiscal_year_path(year) if reopenable),
          # Un exercice VIDE et OUVERT se supprime (une structure créée par
          # erreur). Dès qu'il porte une écriture, le modèle refuse ; une fois
          # clôturé, on ne défait pas un arrêté d'un clic.
          destroy: (view.finance_fiscal_year_path(year) if !year.closed? && entries.zero?)
        }
      }
    end

    def title(year) = "Exercice #{year.label}"

    def account(account) = { code: account.code, name: account.name }

    def modes(service)
      Accounting::CloseFiscalYear::OPENING_MODES.map do |mode|
        { label: Accounting::CloseFiscalYear::OPENING_MODE_LABELS.fetch(mode), current: service.opening == mode,
          href: view.closing_finance_fiscal_year_path(service.fiscal_year, opening: mode) }
      end
    end

    # L'à-nouveau se lit par compte ; le détail par tiers se compte seulement.
    # Le total des deux côtés se fait ligne à ligne : un compte qui a des tiers
    # au débit et d'autres au crédit y compte des deux côtés.
    def opening_rows(preview)
      preview.opening_lines.group_by(&:account).map do |account, group|
        cents = group.sum(&:cents)
        account(account).merge(third_parties: group.count(&:third_party), cents: cents, debit_cents: group.sum(&:debit_cents),
                               credit_cents: group.sum(&:credit_cents), detail: opening_detail(preview, account, cents))
      end
    end

    # Un compte de l'à-nouveau : son solde au dernier jour et, au résultat
    # reporté, le résultat que la clôture va y verser.
    def opening_detail(preview, account, cents)
      year = preview.fiscal_year
      side = "credit" if cents.negative?
      balance = account.persisted? && detail("ecritures", comptes: account.id, structures: year.legal_entity_id, colonne: "solde", sens: side,
                                                          du: year.starts_on.iso8601, au: year.ends_on.iso8601)
      return balance unless account.code == GeneralAccount::RETAINED_EARNINGS_CODE && !preview.result_cents.zero?

      sign = side ? 1 : -1
      parts(account.to_s, [
        part("Solde au #{long_date(year.ends_on)}", cents.abs - (sign * preview.result_cents), detail: balance || nil),
        part("Résultat de l'exercice", sign * preview.result_cents, detail: result_detail(year, side))
      ])
    end

    def result_detail(year, side)
      detail("ecritures", classes: "6,7", affectation: "1", par: "compte", structures: year.legal_entity_id, sens: side,
                          du: year.starts_on.iso8601, au: year.ends_on.iso8601)
    end
  end
end
