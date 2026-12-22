require Rails.root.join("lib/xlsx/writer")

module Accounting
  # La balance et le grand livre d'une structure en classeur Excel (Michael,
  # 2026-12-22) : ce que Winbooks imprimait en fin d'exercice, sur la période
  # que l'écran affiche. Les montants y sont des nombres et les dates des
  # dates, pour additionner et filtrer sans retouche.
  #
  # Une seule structure et un seul exercice à la fois : additionner deux
  # comptabilités, ou compter un à-nouveau par-dessus l'année qu'il résume, ne
  # donne aucun chiffre juste.
  class BooksWorkbook
    def self.exportable?(entity, from, to)
      from <= to && entity.fiscal_year_for(from) == entity.fiscal_year_for(to)
    end

    def initialize(entity:, from:, to:)
      @entity = entity
      @from = from
      @to = to
    end

    def trial_balance = Xlsx::Writer.workbook([balance_sheet])

    # Tout le grand livre, avec sa balance en seconde feuille ; ou un seul
    # compte (et un seul tiers), tel que l'écran l'affiche.
    def ledger(account: nil, third_party_id: GeneralLedger::ANY)
      book = GeneralLedger.new(entities: @entity, from: @from, to: @to, account: account, third_party_id: third_party_id)
      sheets = [ledger_sheet(book)]
      sheets << balance_sheet unless account
      Xlsx::Writer.workbook(sheets)
    end

    def filename(kind, account: nil)
      [kind, account&.code, @entity.name.parameterize, @from.iso8601, @to.iso8601].compact.join("-") + ".xlsx"
    end

    private

    def euros(cents) = cents / 100.0
    def side(cents) = cents.positive? ? euros(cents) : nil

    def balance_sheet
      balance = TrialBalance.new(entities: @entity, from: @from, to: @to)
      rows = balance.rows.map do |row|
        [row.account.code, row.account.name, euros(row.opening_cents), euros(row.debit_cents), euros(row.credit_cents),
         side(row.closing_cents), side(-row.closing_cents)]
      end
      closings = balance.rows.map(&:closing_cents)
      rows << Xlsx::Writer::Bold.new(["Total", nil, euros(balance.opening_cents), euros(balance.debit_cents), euros(balance.credit_cents),
                                      euros(closings.select(&:positive?).sum), euros(-closings.select(&:negative?).sum)])
      { sheet: "Balance", rows: rows, widths: [10, 44, 15, 15, 15, 15, 15], frozen: 2,
        header: ["Compte", "Intitulé", "Report", "Débit", "Crédit", "Solde débiteur", "Solde créditeur"] }
    end

    def ledger_sheet(book)
      { sheet: "Grand livre", rows: book.sections.flat_map { |section| section_rows(section) },
        widths: [10, 30, 12, 27, 48, 28, 20, 14, 14, 15, 10], frozen: 2, filter: true,
        header: ["Compte", "Intitulé", "Date", "Pièce", "Libellé", "Tiers", "Pôle", "Débit", "Crédit", "Solde", "Lettrage"] }
    end

    def section_rows(section)
      account = [section.account.code, section.account.name]
      rows = [[*account, @from, nil, "Report", nil, nil, nil, nil, euros(section.opening_cents)]]
      section.running.each do |line, balance|
        entry = line.journal_entry
        rows << [*account, entry.entry_date, entry.reference, line.label.presence || entry.label, line.third_party&.name,
                 line.team&.name, side(line.debit_cents), side(line.credit_cents), euros(balance), line.lettering&.code]
      end
      rows << Xlsx::Writer::Bold.new([*account, @to, nil, "Total #{section.account.code}", nil, nil,
                                      euros(section.debit_cents), euros(section.credit_cents), euros(section.closing_cents)])
    end
  end
end
