module Retreats
  # Ce que dit le devis d'une mise au vert, en données simples : c'est ce qui se
  # fige dans `RetreatQuote#document` et que lisent le PDF et la page du devis.
  # Les montants viennent de `Estimate` ; ici on ajoute quantités, prix unitaires
  # et le détail attendu sur un devis.
  class QuoteDocument
    # `billing` : le panier passé par `BillingCheck` (numéro de TVA mis en forme).
    def initialize(selection, billing:)
      @selection = selection
      @billing = billing
      @estimate = Estimate.new(selection)
    end

    def to_h
      {
        title: formula.title, dates: dates, hours: "Arrivée à #{hour(formula.starts)}, départ à #{hour(formula.ends)}",
        group: group, client: client, lines: lines, flexible: @selection.flexible?,
        overnight: @selection.overnight?, **@estimate.to_h.except(:lines)
      }
    end

    private

    def formula = @selection.formula

    def client
      invoiced = @billing.invoice_requested
      {
        name: (@billing.billing_name if invoiced) || @selection.text("organization"),
        address: ([@billing.billing_address, [@billing.billing_zip, @billing.billing_city].compact.join(" "), country] if invoiced),
        vat: (@billing.billing_vat.presence if invoiced),
        contact: [@selection.text("first_name"), @selection.text("last_name")].compact.join(" "),
        email: @selection.text("email"), phone: @selection.text("phone")
      }
    end

    def country
      code = @billing.billing_country
      Reservations::BillingCheck::COUNTRIES[code] unless code == "BE"
    end

    def dates
      if @selection.flexible?
        "Dates à convenir, en #{@selection.months.map { |month| I18n.l(month, format: '%B %Y') }.to_sentence(last_word_connector: ' ou ', two_words_connector: ' ou ')}"
      elsif @selection.overnight?
        "Du #{day(@selection.arrival)} au #{day(@selection.departure)}"
      else
        day(@selection.arrival).upcase_first
      end
    end

    def group
      people = "#{@selection.people} #{'personne'.pluralize(@selection.people)}"
      return people unless @selection.overnight?

      sleepers = @selection.sleepers
      sleepers == @selection.people ? "#{people}, toutes sur place la nuit" : "#{people}, dont #{sleepers} sur place la nuit"
    end

    # Même ordre que les lignes d'`Estimate`, dont chacune garde son montant.
    def lines
      details = [
        ([formula.nights, "nuit", "Gîte entier, draps de lit inclus"] if @selection.lodging),
        ([formula.nights, "nuit", "Pour votre facilitateur·rice"] if @selection.tiny_house),
        ([1, "forfait", hall_detail] if @selection.hall?),
        *@selection.wishes.map { |wish| wish_detail(wish) }
      ].compact
      @estimate.lines.zip(details).map { |line, (quantity, unit, detail)| line_for(line, quantity, unit, detail) }
    end

    # Un forfait (deux nuits à prix réduit, minimum d'une activité) dont le prix
    # unitaire ne tombe pas juste s'écrit en une unité.
    def line_for(line, quantity, unit, detail)
      quantity, unit = 1, "forfait" unless (line[:amount_cents] % quantity).zero?
      { label: line[:label].split(" · ").first, detail: detail, quantity: quantity, unit: unit.pluralize(quantity),
        unit_cents: line[:amount_cents] / quantity, amount_cents: line[:amount_cents] }
    end

    def wish_detail(wish)
      experience = wish[:experience]
      schedule = wish[:starts_at] ? "le matin, de 10h à 12h" : "horaire à fixer ensemble"
      by_head = experience.price_cents.to_i * wish[:people]
      amount = Pricing::ExperienceLine.amount_cents(experience, participants: wish[:people])
      people = "#{wish[:people]} #{'personne'.pluralize(wish[:people])}"
      return [wish[:people], "personne", schedule.upcase_first] if by_head.positive? && by_head == amount

      [1, "forfait", "#{people}, #{schedule}"]
    end

    def hall_detail
      moments = @selection.slots.filter_map do |rank, parts|
        next if parts.empty?

        names = parts.map { |part| part == "soir" ? "soirée" : arrival_afternoon?(rank) ? "fin d'après-midi" : "journée" }
        "#{day_name(rank)} #{names.join(' et ')}"
      end
      "#{moments.join(', ').upcase_first}.\nCompris : écran, vidéoprojecteur, flipchart, WiFi ; café, thé et tisanes en libre-service."
    end

    def arrival_afternoon?(rank) = rank.zero? && @selection.overnight?

    def day_name(rank)
      return "jour #{rank + 1}" if @selection.flexible?

      I18n.l(@selection.arrival + rank, format: "%a %-d/%-m")
    end

    def day(date) = I18n.l(date, format: "%A #{date.day == 1 ? '1er' : '%-d'} %B %Y")
    def hour(time) = "#{time.to_i}h"
  end
end
