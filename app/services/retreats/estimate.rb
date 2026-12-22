module Retreats
  # Le budget d'une mise au vert, ligne par ligne, au barème de Claudy
  # (`PricingModel`, comme /reservation). La salle tient en UNE ligne, sans le
  # détail des jours (Michael, 2026-12-22), et les activités souhaitées comptent
  # dans le total annoncé, jamais dans l'acompte.
  class Estimate
    def initialize(selection)
      @selection = selection
    end

    def lines
      @lines ||= [
        lodging_line(@selection.lodging, quote.lodging_only_cents),
        lodging_line(@selection.tiny_house, quote.extra_lodging_cents),
        ({ label: Catalog::HALLS[@selection.hall][:name], amount_cents: quote.spaces_cents } if @selection.hall?),
        *@selection.wishes.map { |wish| wish_line(wish) }
      ].compact
    end

    def total_cents = lines.sum { |line| line[:amount_cents] }
    def per_person_cents = (total_cents / @selection.people.to_f).round
    def deposit_cents = quote.deposit_cents.to_i
    def caution_cents = @selection.disc? ? Catalog::DISC_CAUTION_CENTS : 0

    def to_h
      { lines: lines, total_cents: total_cents, per_person_cents: per_person_cents,
        deposit_cents: deposit_cents, caution_cents: caution_cents }
    end

    private

    def quote = @quote ||= @selection.draft(arrival: @selection.pricing_arrival).quote

    def lodging_line(lodging, cents)
      nights = @selection.formula.nights
      { label: "#{lodging.name} · #{nights} #{'nuit'.pluralize(nights)}", amount_cents: cents } if lodging
    end

    def wish_line(wish)
      per_person = wish[:experience].price_cents.to_i.positive?
      { label: [wish[:experience].name, ("#{wish[:people]} pers." if per_person)].compact.join(" · "),
        amount_cents: Pricing::ExperienceLine.amount_cents(wish[:experience], participants: wish[:people]) }
    end
  end
end
