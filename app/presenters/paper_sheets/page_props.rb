module PaperSheets
  # Les fiches papier du bar et du cellier (`finance/paper_sheets/*`) : la
  # liste, le formulaire, et la grille d'encodage.
  class PageProps
    STATUS_KINDS = { "open" => "todo", "encoded" => "ok", "archived" => "off" }.freeze

    def initialize(view:)
      @view = view
    end

    def index(sheets)
      {
        sheets: sheets.map do |sheet|
          entries = sheet.account_entries.to_a
          { id: sheet.id, month: month_name(sheet), channel: sheet.channel_label,
            status: { kind: STATUS_KINDS.fetch(sheet.status, "wait"), label: sheet.status_label },
            entries_count: entries.size, total_cents: entries.sum(&:amount_cents), url: view.encode_finance_paper_sheet_path(sheet) }
        end,
        urls: { new: view.new_finance_paper_sheet_path }
      }
    end

    def form(sheet)
      {
        sheet: { period_month: sheet.period_month&.iso8601.to_s, channel: sheet.channel, entry_mode: sheet.entry_mode, notes: sheet.notes.to_s },
        title: (title(sheet) if sheet.persisted?),
        photo: photo_props(sheet),
        channels: PaperSheet::CHANNELS.map { |channel| { value: channel, label: PaperSheet::CHANNEL_LABELS.fetch(channel, channel) } },
        entry_modes: PaperSheet::ENTRY_MODES.map { |mode| { value: mode, label: PaperSheet::ENTRY_MODE_LABELS.fetch(mode) } },
        urls: { index: view.finance_paper_sheets_path, encode: (view.encode_finance_paper_sheet_path(sheet) if sheet.persisted?),
                update: (view.finance_paper_sheet_path(sheet) if sheet.persisted?) }
      }
    end

    # `entries` : les écritures de la fiche, `{ [compte, article] => AccountEntry }`.
    def encode(sheet, items:, accounts:, entries:)
      {
        title: title(sheet),
        channel: sheet.channel_label,
        notes: sheet.notes.presence,
        photo: photo_props(sheet),
        entry_mode: sheet.entry_mode,
        accounts: accounts.map { |account| { id: account.id, name: account.name, code: account.code } },
        items: items.map { |item| { id: item.id, name: item.name, unit: item.unit_label, price_cents: sheet.price_for(item)&.member_price_cents } },
        cells: entries.filter_map do |(account_id, item_id), entry|
          { account_id: account_id, item_id: item_id, value: cell_value(sheet, entry), locked: entry.locked? } if item_id
        end,
        urls: { index: view.finance_paper_sheets_path, edit: view.edit_finance_paper_sheet_path(sheet), save: view.save_encoding_finance_paper_sheet_path(sheet),
                catalog: view.finance_catalog_index_path(channel: sheet.channel) }
      }
    end

    private

    attr_reader :view

    # Ce que la case montre : la quantité ou le montant, selon la fiche. Une
    # écriture reprise en montants n'a pas de quantité : sa case reste vide.
    def cell_value(sheet, entry)
      return format("%.2f", entry.amount_cents / 100.0).tr(".", ",") unless sheet.quantity_mode?

      entry.quantity ? view.number_with_precision(entry.quantity, precision: 3, strip_insignificant_zeros: true, delimiter: "") : ""
    end

    # L'original, sans variante : libvips n'est pas installé en production.
    def photo_props(sheet)
      return unless sheet.photo.attached? && sheet.photo.persisted?

      { url: view.rails_blob_path(sheet.photo, only_path: true), filename: sheet.photo.filename.to_s, image: sheet.photo.image? }
    end

    def title(sheet) = "#{sheet.channel_label}, #{month_name(sheet).downcase}"
    def month_name(sheet) = I18n.l(sheet.period_month, format: "%B %Y").upcase_first
  end
end
