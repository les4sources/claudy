module Finance
  # Ce que la TVA de la SRL coûte aux 4 Sources (Michael, 2026-12-30).
  #
  # Une personne payée en reprise de compte gérant l'est par la SRL, qui facture
  # son travail à la Fondation avec 21 % de TVA. La Fondation ne la récupère
  # pas : cette TVA se prend sur sa part à elle.
  #
  # Pour chaque prestation :
  #
  #   reste = payé par le client − frais − rémunération − TVA
  #
  # La TVA se calcule sur la RÉMUNÉRATION facturée par la SRL, pas sur ce que
  # paie le client : à 70 / 30, elle prend 14,70 € des 30 €, il reste 15,30 €.
  #
  # QUI PASSE PAR LA SRL : le tiers figé sur le relevé ou le règlement, sinon
  # « payé via » de la personne (`Human#carrier_payee`). Un partage de revenus
  # d'hébergement passe toujours par elle (Michael, 2026-12-30), même si son
  # accord est au nom de la personne.
  #
  # Une seule sorte de source par prestation, jamais les factures : elles
  # arrivent des mois plus tard et en mélangent plusieurs. Ce que la SRL a
  # facturé se lit à part (`Finance::VatCostInvoices`).
  class VatCost
    KINDS = %w[events activities meals shares].freeze

    # Le prix demandé au client pour une heure d'activité du catalogue, et ce que
    # la SRL verse à la personne sur les 40 € qu'elle facture (Michael).
    CLIENT_HOURLY_CENTS = 6_000
    PERSON_HOURLY_CENTS = 3_000

    # `invoiced_vat` : la part de cette TVA que la SRL a déjà facturée (relevé ou
    # part d'événement lié à sa facture) ; le reste est à venir.
    # `vat` reste un Rational : on n'arrondit que les sommes, comme un relevé.
    Item = Struct.new(:key, :kind, :date, :label, :person, :through_company, :revenue_cents, :costs_cents, :fee_cents, :vat, :invoiced_vat, keyword_init: true)

    class Sums
      attr_reader :items

      def initialize(items) = @items = items

      def count = items.size
      def revenue_cents = items.sum(&:revenue_cents)
      def costs_cents = items.sum(&:costs_cents)
      def fee_cents = items.sum(&:fee_cents)
      def vat_cents = items.sum(&:vat).round
      def invoiced_vat_cents = items.sum(&:invoiced_vat).round
      # La part des 4 Sources si aucune TVA ne s'ajoutait, et avec.
      def before_vat_cents = revenue_cents - costs_cents - fee_cents
      def after_vat_cents = before_vat_cents - vat_cents
    end

    attr_reader :year

    def initialize(year:, today: Date.current)
      @year = year.to_i
      @today = today
    end

    def rate = @rate ||= Kitchen::CookShare.vat_percent

    def sums(kind) = (@sums ||= {})[kind] ||= Sums.new(items_for(kind))

    # Les totaux additionnent les montants arrondis de chaque sorte : la page
    # tombe juste.
    %i[count revenue_cents costs_cents fee_cents vat_cents invoiced_vat_cents before_vat_cents after_vat_cents].each do |name|
      define_method(name) { KINDS.sum { |kind| sums(kind).public_send(name) } }
    end

    # Les événements passés qui ont une recette et des organisateurs mais pas de
    # règlement : leur partage n'est pas encore décidé, ils ne comptent pas.
    def unsettled_events
      @unsettled_events ||= Event.where(ends_at: range.first.beginning_of_day..[range.last, @today].min.end_of_day)
                                 .where.missing(:event_settlement).where(id: EventOrganizer.select(:event_id))
                                 .count { |event| event.shared_revenue_cents.positive? }
    end

    def range = Date.new(year, 1, 1)..Date.new(year, 12, 31)

    private

    def items_for(kind) = send(kind).sort_by { |item| [item.date, item.key] }

    def vat_on(cents) = Rational(cents * rate, 100)

    def events
      EventSettlement.joins(:event).where(organizers_cents: 1..).where(events: { starts_at: range.first.beginning_of_day..range.last.end_of_day })
                     .includes(:event, event_settlement_lines: :third_party).map do |settlement|
        lines = settlement.event_settlement_lines
        company = lines.select(&:third_party_id)
        Item.new(key: "event-#{settlement.id}", kind: "events", date: settlement.event.starts_at.to_date, label: settlement.event.name,
                 person: lines.map { |line| person_name(line.human_id) }.join(", "), through_company: company.any?,
                 revenue_cents: settlement.revenue_cents, costs_cents: settlement.costs_cents, fee_cents: settlement.organizers_cents,
                 vat: vat_on(company.sum(&:amount_cents)),
                 invoiced_vat: vat_on(company.select(&:purchase_invoice_id).sum(&:amount_cents)))
      end
    end

    # Les activités tenues pour lesquelles quelqu'un est payé. Le prix est celui
    # du barème, comme au Reporting (`Reports::ActivityReport`), zéro quand le
    # séjour est offert.
    def activities
      bookings = ExperienceBooking.held.joins(:stay, :experience_availability)
                                  .where(experience_availabilities: { available_on: range })
                                  .where("stays.status IS NULL OR stays.status NOT IN (?)", Stay::CANCELED_STATUSES)
                                  .includes(:stay, :experience_availability, carrier_statement_line: :carrier_statement).to_a
      experiences = Experience.unscoped.where(id: bookings.map { |booking| booking.experience_availability.experience_id }).index_by(&:id)

      bookings.filter_map do |booking|
        line = reported_line(booking)
        fee = (line&.fee_cents || booking.carrier_fee_cents).to_i
        experience = experiences[booking.experience_availability.experience_id]
        next if fee.zero? || experience.nil?

        human_id = line&.carrier_statement&.human_id || booking.performed_by_id || experience.human_id
        build(kind: "activities", key: "activity-#{booking.id}", date: booking.experience_availability.available_on, label: experience.name,
              human_id: human_id, line: line, fee: fee, costs: 0,
              revenue: offered?(booking.stay) ? 0 : Pricing::ExperienceLine.amount_cents(experience, participants: booking.participants))
      end
    end

    def meals
      Kitchen::CookShare.served.where(date: range).includes(:stay, carrier_statement_line: :carrier_statement).filter_map do |order|
        line = reported_line(order)
        fee = (line&.fee_cents || order.cook_fee_effective_cents).to_i
        next if fee.zero?

        build(kind: "meals", key: "meal-#{order.id}", date: order.date, label: CarrierStatements::Generate.meal_label(order),
              human_id: line&.carrier_statement&.human_id || order.responsible_human_id, line: line, fee: fee,
              costs: Kitchen::CookShare.new(order).consumables_cents, revenue: offered?(order.stay) ? 0 : order.price_cents.to_i)
      end
    end

    # Les relevés émis : un trimestre en cours bouge encore.
    def shares
      RevenueShareStatement.where.not(status: "draft").where(period_from: range)
                           .includes(revenue_share_agreement: :lodging).map do |statement|
        agreement = statement.revenue_share_agreement
        Item.new(key: "share-#{statement.id}", kind: "shares", date: statement.period_to,
                 label: [agreement.lodging&.name, statement.period_label].compact.join(" · "),
                 person: agreement.beneficiary_name, through_company: true, revenue_cents: statement.base_cents, costs_cents: 0,
                 fee_cents: statement.share_cents, vat: vat_on(statement.share_cents), invoiced_vat: 0)
      end
    end

    def build(kind:, key:, date:, label:, human_id:, line:, fee:, costs:, revenue:)
      company = line ? line.carrier_statement.third_party_id : people[human_id]&.carrier_payee_id
      Item.new(key: key, kind: kind, date: date, label: label, person: person_name(human_id), through_company: company.present?,
               revenue_cents: revenue, costs_cents: costs, fee_cents: fee, vat: company ? vat_on(fee) : 0,
               invoiced_vat: company && line&.carrier_statement&.purchase_invoice_id ? vat_on(fee) : 0)
    end

    # La ligne d'un relevé supprimé ne compte pas : la prestation est à relever.
    def reported_line(source)
      line = source.carrier_statement_line
      line if line&.carrier_statement
    end

    # Un séjour à 0 € : ses lignes gardent leur tarif, personne ne les a payées.
    def offered?(stay) = stay&.price_override_cents == 0

    def person_name(id) = people[id]&.name || "Personne supprimée"

    # Une personne passée inactive garde ce qu'elle a fait.
    def people = @people ||= Human.including_inactive.index_by(&:id)
  end
end
