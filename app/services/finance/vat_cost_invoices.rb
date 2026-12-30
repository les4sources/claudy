module Finance
  # Ce que la SRL a facturé à la Fondation dans l'année, et la TVA payée dessus
  # (Michael, 2026-12-30). Lu dans le grand livre de la SRL comme sa
  # déclaration (`Accounting::Vat::Reader`) : les factures reprises y sont.
  #
  # Chaque facture va dans un seul groupe :
  # - `bakery` : la production de pain, reconnue à son libellé (sur la vente, ou
  #   sur la facture d'achat du même numéro côté Fondation) ;
  # - `activities` : celle qui comprend des relevés de porteur ou des parts
  #   d'événement. Ce qui y est lié est déjà compté par `Finance::VatCost` :
  #   il ne reste ici que ce que Claudy ne sait pas rattacher ;
  # - `others` : le reste (fonctions support, informatique…).
  class VatCostInvoices
    GROUPS = %w[bakery activities others].freeze
    BAKERY = /\bpains?\b|boulang/i
    NUMBER = /\b20\d{2}-\d{3}\b/

    Invoice = Struct.new(:id, :group, :number, :date, :label, :net_cents, :vat_cents, :linked_net_cents, :linked_vat_cents, keyword_init: true) do
      def open_net_cents = net_cents - linked_net_cents
      def open_vat_cents = vat_cents - linked_vat_cents
    end

    def initialize(year:)
      @range = Date.new(year.to_i, 1, 1)..Date.new(year.to_i, 12, 31)
    end

    def group(name) = invoices.select { |invoice| invoice.group == name }

    # La TVA d'un groupe, sans ce qui est déjà compté par prestation.
    def open_vat_cents(name) = group(name).sum(&:open_vat_cents)

    def total_vat_cents = invoices.sum(&:vat_cents)

    def invoices
      @invoices ||= company ? sales.map { |operation| invoice(operation) } : []
    end

    private

    def company = @company ||= LegalEntity.actives.find_by(form: "srl", vat_regime: "subject")

    def sales
      reader = Accounting::Vat::Reader.new(company)
      reader.operations(reader.scope.where(journal: "sales", entry_date: @range)).select { |operation| to_foundation?(operation) }
    end

    # Le client « Les 4 Sources » des ventes de la SRL : un tiers, sans lien en
    # base avec l'entité juridique. Sans tiers, on garde la vente.
    def to_foundation?(operation)
      operation.third_party.nil? || operation.third_party.name.match?(/4 sources/i)
    end

    def invoice(operation)
      entry = operation.entry
      number = entry.label.to_s[NUMBER]
      purchase = purchases[number]
      linked = linked_net(purchase)
      object = purchase&.purchase_invoice_lines&.filter_map { |line| line.label.presence }&.first
      title = entry.label.to_s.sub(NUMBER, "").gsub(/\A[\s·]+|[\s·]+\z/, "")
      title = object if object && !title.match?(BAKERY) && entry.source_type != "SalesInvoice" && title.match?(/\A(les 4 sources[\s·]*)+\z/i)
      vat = operation.vat_cents
      net = operation.bases.values.sum
      Invoice.new(id: entry.id, group: group_of("#{entry.label} #{object}", linked), number: number, date: entry.entry_date,
                  label: title.presence || object || entry.label, net_cents: net, vat_cents: vat, linked_net_cents: linked,
                  linked_vat_cents: net.zero? ? 0 : Rational(vat * linked, net).round)
    end

    def group_of(text, linked)
      return "activities" if linked.positive?

      text.match?(BAKERY) ? "bakery" : "others"
    end

    # Les factures d'achat encodées, par numéro : c'est à elles que se lient les
    # relevés et les parts d'événement.
    def purchases
      @purchases ||= PurchaseInvoice.invoices.where(third_party_id: payees).where.not(number: nil).order(:id)
                                    .includes(:purchase_invoice_lines).index_by { |purchase| purchase.number[NUMBER] }
    end

    # Les sociétés par lesquelles une personne est payée.
    def payees = Human.including_inactive.where.not(carrier_payee_id: nil).reorder(nil).select(:carrier_payee_id)

    # Hors TVA : un relevé de repas la comprend, pas les autres.
    def linked_net(purchase)
      return 0 if purchase.nil?

      CarrierStatement.where(purchase_invoice_id: purchase.id).sum("total_fee_cents - vat_cents").to_i +
        EventSettlementLine.where(purchase_invoice_id: purchase.id).sum(:amount_cents)
    end
  end
end
