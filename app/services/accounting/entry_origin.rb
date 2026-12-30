module Accounting
  # D'où vient une écriture : le document métier qui l'a produite, dit en
  # clair, avec le chemin de son écran quand il en a un. Une écriture ne se
  # corrige pas sur elle-même : c'est là-bas qu'on va.
  class EntryOrigin
    include Rails.application.routes.url_helpers

    KIND_LABELS = {
      "CashEntry" => "Ligne de trésorerie",
      "PurchaseInvoice" => "Facture d'achat",
      "SalesInvoice" => "Facture de vente",
      "ExpenseReport" => "Note de frais",
      "CarrierStatement" => "Relevé de porteur",
      "ConsignmentReport" => "Relevé de dépôt-vente",
      "RevenueShareStatement" => "Partage de revenus",
      "EventSettlement" => "Règlement d'événement",
      "EventSettlementLine" => "Part d'événement déjà facturée",
      "ManualEntry" => "Opération diverse",
      "FixedAssetDepreciation" => "Dotation aux amortissements",
      "GiftVoucherRedemption" => "Bon cadeau utilisé",
      "FiscalYear" => "Clôture d'exercice",
      "LedgerDocument" => "Reprise d'un ancien logiciel"
    }.freeze

    def initialize(entry)
      @entry = entry
    end

    def label
      return without_source if @entry.source_type.blank?

      source ? [kind_label, detail].compact_blank.join(" · ") : "#{kind_label} (supprimée depuis)"
    end

    # La nature de la pièce, sans rien en citer.
    def kind_label
      return without_source if @entry.source_type.blank?

      KIND_LABELS.fetch(@entry.source_type, @entry.source_type)
    end

    def path
      case source
      when CashEntry then finance_cash_entry_path(source)
      when PurchaseInvoice then finance_purchase_invoice_path(source)
      when SalesInvoice then finance_sales_invoice_path(source)
      when ExpenseReport then finance_expense_report_path(source)
      when CarrierStatement then finance_carrier_statement_path(source)
      when ConsignmentReport then finance_consignment_report_path(source)
      when RevenueShareStatement then finance_revenue_share_statement_path(source)
      when EventSettlement, EventSettlementLine then event_path(source.event, tab: "comptabilite")
      when ManualEntry then finance_manual_entry_path(source)
      when FixedAssetDepreciation then finance_fixed_assets_path
      when GiftVoucherRedemption then gift_voucher_path(source.gift_voucher)
      when FiscalYear then finance_fiscal_years_path
      end
    end

    private

    # Lu avec le scope par défaut : une pièce supprimée ne mène nulle part.
    def source
      return @source if defined?(@source)

      @source = @entry.source_type.present? ? @entry.source : nil
    end

    def without_source
      return "Contre-passation" if @entry.reversal_of_id
      return "Passation annulée" if @entry.reversal

      "Aucune pièce liée"
    end

    def detail
      case source
      when CashEntry then [source.cash_account&.name, source.counterparty_name].compact_blank.join(" · ")
      when PurchaseInvoice, CarrierStatement, ConsignmentReport, RevenueShareStatement then source.reference
      when EventSettlementLine then source.payable_label
      when ManualEntry, SalesInvoice, ExpenseReport, EventSettlement, FiscalYear then source.label
      when FixedAssetDepreciation then source.fixed_asset&.name
      when GiftVoucherRedemption then source.gift_voucher&.code
      when LedgerDocument then source.external_ref
      end
    end
  end
end
