module Situation
  # Ce que la TVA de la SRL coûte aux 4 Sources, en props React (Michael,
  # 2026-12-30). Tous les montants viennent de `Finance::VatCost` (prestation par
  # prestation) et de `Finance::VatCostInvoices` (ce que la SRL a facturé) ; ici
  # on ne fait que les dire.
  class VatCostProps
    include Reports::YearProps

    KINDS = {
      "events" => ["Activités de l’agenda", "événement", "Les initiations et stages vendus par les 4 Sources, réglés avec leurs organisateurs."],
      "activities" => ["Activités du catalogue", "activité", "Les activités réservées avec un séjour, au tarif de leur fiche."],
      "meals" => ["Repas des séjours", "service", "Les repas cuisinés pour les groupes, consommables déduits."],
      "shares" => ["Partage de revenus", "relevé", "Les hébergements dont les recettes sont partagées avec leur propriétaire."]
    }.freeze

    def initialize(view:, year:)
      @view = view
      @year = year
      @cost = Finance::VatCost.new(year: year)
      @invoices = Finance::VatCostInvoices.new(year: year)
    end

    def to_h
      { **year_props, rate: @cost.rate,
        kinds: Finance::VatCost::KINDS.map { |kind| kind(kind) },
        totals: amounts(@cost),
        rules: rules,
        invoices: invoices,
        # Toute la TVA liée à une activité : par prestation, plus ce que la SRL
        # a facturé sans que Claudy sache pour quelle prestation.
        known_vat_cents: @cost.vat_cents + @invoices.open_vat_cents("bakery") + @invoices.open_vat_cents("activities") }
    end

    private

    attr_reader :year

    def kind(key)
      label, unit, text = KINDS.fetch(key)
      sums = @cost.sums(key)
      { key: key, label: label, text: text, count: sums.count, unit: unit, **amounts(sums), note: note(key, sums),
        items: sums.items.map { |item| item(item) } }
    end

    def amounts(sums)
      { revenue_cents: sums.revenue_cents, costs_cents: sums.costs_cents, fee_cents: sums.fee_cents, vat_cents: sums.vat_cents,
        before_cents: sums.before_vat_cents, after_cents: sums.after_vat_cents }
    end

    def item(item)
      vat = item.vat.round
      { key: item.key, date: I18n.l(item.date, format: "%-d %b"), label: item.label, person: item.person,
        through_company: item.through_company, revenue_cents: item.revenue_cents, costs_cents: item.costs_cents,
        fee_cents: item.fee_cents, vat_cents: vat, after_cents: item.revenue_cents - item.costs_cents - item.fee_cents - vat }
    end

    def note(key, sums)
      case key
      when "events"
        count = @cost.unsettled_events
        return if count.zero?

        count == 1 ? "1 événement passé n’est pas encore réglé : il ne compte pas." : "#{count} événements passés ne sont pas encore réglés : ils ne comptent pas."
      when "activities"
        direct = Finance::VatCost::Sums.new(sums.items.reject(&:through_company))
        return if direct.count.zero? || direct.count == sums.count

        "Dont #{euros(direct.fee_cents)} payés sans passer par la SRL, donc sans TVA."
      when "shares"
        "TVA calculée comme si la SRL facturait déjà ces relevés : dans Claudy, ils sont encore au nom de la personne, sans TVA." if sums.count.positive?
      end
    end

    # --- La règle -----------------------------------------------------------

    # La même chose sur un montant rond, avec les réglages en vigueur.
    def rules
      hourly = Finance::VatCost::CLIENT_HOURLY_CENTS
      carrier = Pricing::Catalog.activity_carrier_hourly_cents
      kept = carrier - Finance::VatCost::PERSON_HOURLY_CENTS
      [rule("events", "Activité de l’agenda", "Sur 100 € après les frais", 10_000, Pricing::Catalog.event_organizer_share_percent * 100),
       rule("meals", "Repas", "Sur 100 € après les consommables", 10_000, Kitchen::CookShare.percent * 100),
       *share_rules,
       rule("company", "Activité du catalogue, via la SRL", "Sur #{euros(hourly)} payés par heure", hourly, carrier,
            note: ("La SRL reçoit #{euros(carrier)}, la personne en touche #{euros(carrier - kept)} : #{euros(kept)} restent à la SRL." if kept.positive?)),
       rule("direct", "Activité du catalogue, en volontariat", "Sur #{euros(hourly)} payés par heure", hourly, carrier, company: false)]
    end

    def share_rules
      RevenueShareAgreement.actives.includes(:lodging).order(:id).map do |agreement|
        rule("share-#{agreement.id}", "Partage de revenus, #{agreement.lodging&.name}", "Sur 100 € de nuitées", 10_000, (agreement.share_percent * 100).round)
      end
    end

    def rule(key, label, basis, revenue, fee, company: true, note: nil)
      vat = company ? Rational(fee * @cost.rate, 100).round : 0
      { key: key, label: label, basis: basis, revenue_cents: revenue, costs_cents: 0, fee_cents: fee, vat_cents: vat,
        before_cents: revenue - fee, after_cents: revenue - fee - vat, note: note }
    end

    # --- Les factures de la SRL ---------------------------------------------

    def invoices
      { total_vat_cents: @invoices.total_vat_cents,
        groups: Finance::VatCostInvoices::GROUPS.to_h do |group|
          rows = @invoices.group(group)
          [group, { net_cents: rows.sum(&:net_cents), vat_cents: rows.sum(&:vat_cents), linked_vat_cents: rows.sum(&:linked_vat_cents),
                    open_vat_cents: rows.sum(&:open_vat_cents), rows: rows.map { |row| invoice(row) } }]
        end }
    end

    def invoice(row)
      { id: row.id, date: I18n.l(row.date, format: "%-d %b"), label: [row.number, row.label].compact_blank.uniq.join(" · "),
        net_cents: row.net_cents, vat_cents: row.vat_cents }
    end

    def euros(cents) = @view.accounting_euros(cents)
  end
end
