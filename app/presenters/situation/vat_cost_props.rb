module Situation
  # Ce que la TVA de la SRL coûte aux 4 Sources, en props React (Michael,
  # 2026-12-30). Tous les montants viennent de `Finance::VatCost` (prestation par
  # prestation) et de `Finance::VatCostInvoices` (ce que la SRL a facturé) ; ici
  # on ne fait que les dire.
  class VatCostProps
    include Reports::YearProps

    KINDS = {
      "events" => ["Événements de l’agenda", "événement", "Les initiations et stages vendus par les 4 Sources, réglés avec leurs organisateurs."],
      "activities" => ["Activités du catalogue", "activité", "Les activités réservées avec un séjour, au tarif de leur fiche."],
      "meals" => ["Repas des séjours", "service", "Les repas cuisinés pour les groupes, consommables déduits."],
      "shares" => ["Nuitées partagées avec un propriétaire", "trimestre", "Les hébergements dont les nuitées sont partagées avec leur propriétaire."]
    }.freeze

    SOURCE_NOTES = { "shares" => "À prévoir : le propriétaire n’est pas encore payé via la SRL, mais doit l’être." }.freeze
    SOURCE_LABELS = { "bakery" => "Production de pain", "activities" => "Activités facturées, date non retrouvée" }.freeze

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
        sources: sources,
        leads: leads }
    end

    private

    attr_reader :year

    # LE total de la page, ligne par ligne : la TVA des prestations, plus ce que
    # la SRL a facturé pour le pain et pour des activités qu'on ne sait pas
    # relier à une prestation. Ce qui n'est pas encore facturé est à venir.
    def sources = @sources ||= build_sources

    def build_sources
      counted = Finance::VatCost::KINDS.map do |key|
        sums = @cost.sums(key)
        source(key, KINDS.fetch(key).first, sums.vat_cents, sums.invoiced_vat_cents, note: SOURCE_NOTES[key])
      end
      invoiced = %w[bakery activities].map do |group|
        vat = @invoices.open_vat_cents(group)
        source("invoices-#{group}", SOURCE_LABELS.fetch(group), vat, vat)
      end
      rows = (counted + invoiced).reject { |row| row[:vat_cents].zero? }
      { rows: rows, vat_cents: rows.sum { |row| row[:vat_cents] }, invoiced_cents: rows.sum { |row| row[:invoiced_cents] },
        upcoming_cents: rows.sum { |row| row[:upcoming_cents] } }
    end

    # Les pistes à étudier (Michael, 2026-12-30) : des idées à vérifier avec la
    # comptable, jamais des conseils. Le gain est un MAXIMUM, la TVA de l'année
    # que la piste ferait disparaître ; deux pistes ne s'additionnent pas.
    # Franchise de TVA : 26 000 € par an en 2027, puis 1 000 € de plus chaque
    # année jusqu'à 30 000 € (loi du 23 septembre 2026).
    def leads
      total = sources[:vat_cents]
      running = @invoices.open_vat_cents("others")
      people = total - @invoices.open_vat_cents("bakery")
      [lead("unit", "Réunir la Fondation et la SRL dans une « unité TVA »",
            "Pour la TVA, les deux structures n’en forment plus qu’une : ce qu’elles se facturent n’a plus de TVA.",
            "Il faut un lien financier, une direction commune et des activités liées. Chacune répond des dettes de TVA de l’autre, l’engagement dure au moins trois ans, et la SRL pourrait récupérer moins de TVA sur ses propres achats.",
            total + running),
       lead("running", "Faire porter le fonctionnement par la Fondation",
            "Le travail de support serait payé par la Fondation elle-même, par exemple avec un contrat de travail : un salaire n’a pas de TVA.",
            "Un salaire a des cotisations sociales, qui peuvent coûter plus que la TVA évitée. Un prestataire extérieur facture souvent la TVA lui aussi.",
            running),
       lead("exempt", "Laisser les personnes facturer elles-mêmes, en franchise de TVA",
            "Un indépendant sous 25 000 € de chiffre d’affaires par an (26 000 € en 2027) peut facturer sans TVA.",
            "Chaque personne doit être indépendante, avec ses cotisations et sa comptabilité, et compter toutes ses autres ventes. Elle ne serait plus payée via son compte dans la SRL.",
            people)].select { |row| row[:gain_cents].positive? }
    end

    def lead(key, label, text, check, gain) = { key: key, label: label, text: text, check: check, gain_cents: gain }

    def source(key, label, vat, invoiced, note: nil)
      { key: key, label: label, vat_cents: vat, invoiced_cents: invoiced, upcoming_cents: vat - invoiced, note: note }
    end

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
        through = sums.fee_cents - direct.fee_cents
        [("#{euros(direct.fee_cents)} versés directement aux personnes, sans la SRL : pas de TVA." if direct.count.positive?),
         ("La SRL garde environ #{euros(through * company_margin_cents / carrier_cents)} : elle verse #{euros(Finance::VatCost::PERSON_HOURLY_CENTS)} par heure sur les #{euros(carrier_cents)} qu’elle facture." if through.positive? && company_margin_cents.positive?)].compact.join(" ").presence
      when "shares"
        "TVA à prévoir : le propriétaire doit être payé via la SRL, qui n’a encore rien facturé." if sums.count.positive?
      end
    end

    # --- La règle -----------------------------------------------------------

    # La même chose sur un montant rond, avec les réglages en vigueur.
    def rules
      hourly = Finance::VatCost::CLIENT_HOURLY_CENTS
      carrier = carrier_cents
      kept = company_margin_cents
      [rule("events", "Événement de l’agenda", "Sur 100 € après les frais", 10_000, Pricing::Catalog.event_organizer_share_percent * 100),
       rule("meals", "Repas", "Sur 100 € après les consommables", 10_000, Kitchen::CookShare.percent * 100),
       *share_rules,
       rule("company", "Activité du catalogue, via la SRL", "Sur #{euros(hourly)} payés par heure", hourly, carrier,
            note: ("La SRL reçoit #{euros(carrier)}, la personne en touche #{euros(carrier - kept)} : #{euros(kept)} restent à la SRL." if kept.positive?)),
       rule("direct", "Activité du catalogue, payée directement", "Sur #{euros(hourly)} payés par heure", hourly, carrier, company: false, note: "Sans la SRL : pas de TVA.")]
    end

    def carrier_cents = Pricing::Catalog.activity_carrier_hourly_cents
    def company_margin_cents = carrier_cents - Finance::VatCost::PERSON_HOURLY_CENTS

    def share_rules
      RevenueShareAgreement.actives.includes(:lodging).order(:id).map do |agreement|
        rule("share-#{agreement.id}", "Nuitées partagées, #{agreement.lodging&.name}", "Sur 100 € de nuitées", 10_000, (agreement.share_percent * 100).round)
      end
    end

    def rule(key, label, basis, revenue, fee, company: true, note: nil)
      vat = company ? Rational(fee * @cost.rate, 100).round : 0
      { key: key, label: label, basis: basis, revenue_cents: revenue, costs_cents: 0, fee_cents: fee, vat_cents: vat,
        before_cents: revenue - fee, after_cents: revenue - fee - vat, note: note }
    end

    # --- Les factures de la SRL ---------------------------------------------

    def invoices
      { total_vat_cents: @invoices.total_vat_cents, last_date: @invoices.invoices.map(&:date).max&.then { |date| I18n.l(date, format: "%-d %B %Y") },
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
