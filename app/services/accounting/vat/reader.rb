module Accounting
  module Vat
    # Lit la TVA dans le grand livre (Michael, 2026-12-22) : pas dans les
    # factures, parce que les pièces reprises de Winbooks et les corrections en
    # opérations diverses n'en sont pas, et que la déclaration doit dire la même
    # chose que les comptes 411 et 451.
    #
    # Une pièce de vente ou d'achat = une écriture du journal Ventes ou Achats,
    # ou une opération diverse qui touche un compte de TVA ET autre chose. Le
    # paiement de la TVA (banque) et la centralisation (411 contre 451) n'en
    # sont pas.
    #
    # Le hors TVA est tout ce qui n'est ni TVA, ni trésorerie, ni le tiers. Le
    # taux d'une vente vient des lignes de sa facture, sinon du rapport entre
    # TVA et hors TVA.
    class Reader
      RECOVERABLE = "411".freeze
      DUE = "451".freeze
      JOURNALS = %w[sales purchases misc].freeze
      RATES = [21, 12, 6].freeze
      # Des centimes d'arrondi, ligne par ligne, avant de dire « taux inconnu ».
      ROUNDING = 5

      def initialize(entity)
        @entity = entity
      end

      def scope = JournalEntry.where(legal_entity_id: @entity.id, journal: JOURNALS)

      # `entries` : une relation ; `late_ids` : les pièces d'un trimestre déjà
      # déposé. Une pièce et sa contre-passation lues ensemble s'effacent.
      def operations(entries, late_ids: [])
        list = entries.includes(:fiscal_year, :reversal, journal_lines: %i[general_account third_party]).order(:entry_date, :id).to_a
        ids = list.to_set(&:id)
        list.reject! { |e| ids.include?(e.reversal_of_id) || ids.include?(e.reversal&.id) }
        load_context(list)
        list.filter_map { |entry| read(entry, late: late_ids.include?(entry.id)) }
      end

      private

      def load_context(list)
        ids = list.map(&:id)
        @treatments = VatTreatment.where(journal_entry_id: ids).pluck(:journal_entry_id, :treatment).to_h
        @sales_invoices = SalesInvoice.where(journal_entry_id: ids).includes(:sales_invoice_lines, :third_party).index_by(&:journal_entry_id)
        @credited = PurchaseInvoice.where(id: list.select { |e| e.source_type == "PurchaseInvoice" }.map(&:source_id), kind: "credit_note").pluck(:id).to_set
      end

      def read(entry, late:)
        lines = entry.journal_lines.to_a
        recoverable = signed(lines, RECOVERABLE)
        due = -signed(lines, DUE)
        kind = kind_of(entry, lines)
        return if kind.nil?

        base_lines = base_of(lines)
        return if base_lines.empty?

        vat = kind == :sale ? due : recoverable
        treatment = @treatments[entry.id]
        bases = kind == :sale ? sale_bases(entry, -base_lines.sum(&:signed_cents), vat) : purchase_bases(base_lines)
        party = party_of(lines) || @sales_invoices[entry.id]&.third_party
        # Une autoliquidation déjà passée au grand livre (411 contre 451) : la
        # taxe se recalcule d'après le régime choisi.
        both = kind == :purchase && !due.zero?
        nature = nature_of(entry, kind, bases.values.sum)
        # Une régularisation ne porte que sa taxe : son régime n'y change rien.
        needs = (kind == :sale ? sale_needs(bases) : purchase_needs(vat, party, both)) unless treatment || nature == :regularisation

        Operation.new(entry: entry, kind: kind, nature: nature, bases: bases, vat_cents: vat, third_party: party,
                      treatment: treatment, late: late, needs: needs)
      end

      def signed(lines, prefix) = lines.select { |l| l.general_account.code.start_with?(prefix) }.sum(&:signed_cents)

      def kind_of(entry, lines)
        return :sale if entry.journal == "sales"
        return :purchase if entry.journal == "purchases"

        codes = lines.map { |l| l.general_account.code }
        return :purchase if codes.any? { |c| c.start_with?(RECOVERABLE) }

        :sale if codes.any? { |c| c.start_with?(DUE) } && codes.any? { |c| c.start_with?("7") }
      end

      def base_of(lines)
        parties = lines.select { |l| l.general_account.code.start_with?("40", "44") }
        named = parties.select(&:third_party_id)
        lines - (named.presence || parties) -
          lines.select { |l| l.general_account.klass == 5 || l.general_account.code.start_with?(RECOVERABLE, DUE) }
      end

      def party_of(lines) = lines.filter_map { |l| l.third_party if l.general_account.code.start_with?("40", "44") }.first

      def sale_bases(entry, base, vat)
        invoice = @sales_invoices[entry.id]
        if invoice
          sign = invoice.credit_note? ? -1 : 1
          by_rate = invoice.sales_invoice_lines.group_by(&:vat_rate).transform_values { |list| sign * list.sum(&:net_amount_cents) }
          return by_rate if by_rate.values.sum == base
        end
        return { 0 => base } if vat.zero?

        { RATES.find { |rate| ((base * rate).quo(100) - vat).abs <= ROUNDING } => base }
      end

      def purchase_bases(lines)
        lines.group_by { |l| purchase_grid(l.general_account) }.transform_values { |list| list.sum(&:signed_cents) }
      end

      def purchase_grid(account)
        return "81" if account.code.start_with?("60")

        account.klass == 2 ? "83" : "82"
      end

      def nature_of(entry, kind, base)
        return :regularisation if entry.reversal_of_id
        return :credit_note if kind == :sale && @sales_invoices[entry.id]&.credit_note?
        return :credit_note if kind == :purchase && entry.source_type == "PurchaseInvoice" && @credited.include?(entry.source_id)

        # Une pièce reprise n'a que son sens pour dire qu'elle crédite.
        entry.journal != "misc" && base.negative? ? :credit_note : :normal
      end

      def sale_needs(bases)
        return "Le taux ne se déduit pas des montants" if bases.key?(nil)

        "Vente sans TVA : dis pourquoi" unless bases.fetch(0, 0).zero?
      end

      def purchase_needs(vat, party, both)
        return "TVA due et déduite sur la même pièce : dis le régime" if both

        "Fournisseur étranger sans TVA : dis le régime" if vat.zero? && foreign?(party)
      end

      def foreign?(party)
        number = party && Reservations::VatNumber.normalize(party.vat_number)
        number.present? && !number.start_with?("BE")
      end
    end
  end
end
