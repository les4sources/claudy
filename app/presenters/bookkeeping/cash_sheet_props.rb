module Bookkeeping
  # La feuille de caisse d'un mois (epic #243) : ses soldes, ses lignes et leur
  # solde courant, la photo de la feuille papier, les motifs à choisir.
  class CashSheetProps < BaseProps
    def initialize(sheet:, view:)
      super(view: view)
      @sheet = sheet
    end

    def to_h
      {
        month: { value: month_param(sheet.month), label: month_name(sheet.month), closed: sheet.closed?,
                 previous_url: month_url(sheet.previous_month), next_url: month_url(sheet.next_month) },
        account_id: sheet.account.id,
        accounts: accounts,
        totals: { opening_cents: sheet.opening_cents, incoming_cents: sheet.incoming_cents,
                  outgoing_cents: sheet.outgoing_cents.abs, closing_cents: sheet.closing_cents,
                  opening_detail: detail("ecritures", comptes: sheet.account.general_account_id, structures: sheet.account.legal_entity_id, colonne: "report",
                                                      du: sheet.from.iso8601, au: sheet.to.iso8601) },
        rows: sheet.rows.map { |row| row_props(row) },
        excluded: sheet.excluded_entries.map { |entry| { id: entry.id, date: long_date(entry.entry_date), label: entry.label, reason: entry.excluded_reason } },
        photo: photo,
        motifs: motifs,
        urls: { create: view.finance_cash_sheet_lines_path, counts: view.finance_cash_counts_path, count: view.new_finance_cash_count_path,
                motifs: view.finance_cash_motifs_path,
                photo: view.finance_cash_sheet_photo_path(month: month_param(sheet.month), cash_account_id: sheet.account.id) }
      }
    end

    private

    attr_reader :sheet

    def month_param(date) = date.strftime("%Y-%m")
    def month_url(date) = view.finance_cash_sheet_path(month: month_param(date), cash_account_id: sheet.account.id)

    # Une pastille par caisse, seulement quand la maison en tient plusieurs.
    def accounts
      list = CashAccount.actives.where(kind: "cash").ordered.to_a
      return [] if list.size < 2

      list.map do |account|
        { label: account.name, current: account == sheet.account,
          href: view.finance_cash_sheet_path(month: month_param(sheet.month), cash_account_id: account.id) }
      end
    end

    # Les motifs actifs, plus ceux que les lignes du mois portent déjà : un
    # motif retiré depuis reste choisi quand on corrige sa ligne.
    def motifs
      active = CashMotif.actives.ordered.to_a
      worn = sheet.entries.filter_map(&:cash_motif).uniq - active
      (active + worn).map do |motif|
        { value: motif.id.to_s, label: "#{motif.label} · #{motif.direction_label}", direction: motif.direction, active: active.include?(motif) }
      end
    end

    def row_props(row)
      entry = row.entry
      {
        id: entry.id, date: long_date(entry.entry_date), label: entry.label, notes: entry.notes.presence,
        motif: entry.cash_motif&.label, account_code: entry.cash_allocations.first&.general_account&.code,
        amount_cents: entry.amount_cents, balance_cents: row.balance_cents,
        fields: { entry_date: field(entry.entry_date), amount_cents: entry.amount_cents.abs, motif_id: field(entry.cash_motif_id),
                  label: field(entry.label), notes: field(entry.notes) },
        urls: { update: view.finance_cash_sheet_line_path(entry), exclude: view.finance_exclude_cash_sheet_line_path(entry), entry: view.finance_cash_entry_path(entry) }
      }
    end

    def photo
      photo = sheet.photo
      return unless photo&.file&.attached?

      { url: view.rails_blob_path(photo.file, disposition: "inline"), image: photo.displayable_image?, pdf: photo.pdf?,
        filename: photo.file.filename.to_s, attached_on: long_date(photo.updated_at.to_date), by: photo.uploaded_by&.display_name }
    end
  end
end
