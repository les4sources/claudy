module Workshops
  # Le budget d'un stage, ligne par ligne, au barème de Claudy (`PricingModel`),
  # avec les mêmes règles que `Retreats::Estimate` : la salle en UNE ligne, les
  # activités dans le total mais jamais dans l'acompte.
  class Estimate
    def initialize(selection)
      @selection = selection
    end

    def lines
      @lines ||= [
        *(@selection.full_package? ? [full_package_line] : [lodging_line, hall_line, kitchen_line]),
        camping_line, *linen_lines, *@selection.wishes.map { |wish| wish_line(wish) }
      ].compact
    end

    def total_cents = lines.sum { |line| line[:amount_cents] }
    def per_person_cents = (total_cents / @selection.people.to_f).round
    def deposit_cents = quote.deposit_cents.to_i
    def caution_cents = @selection.disc? ? Retreats::Catalog::DISC_CAUTION_CENTS : 0

    # La totale, quand elle coûte moins que ce qui est choisi : les 2 salles et la
    # cuisine pro pour moins cher, on le dit.
    def full_package
      candidate = @selection.as_full_package
      return if candidate.nil?

      total = self.class.new(candidate).total_cents
      { total_cents: total, saving_cents: total_cents - total } if total < total_cents
    end

    def to_h
      { lines: lines.map { |line| line.slice(:label, :amount_cents) }, total_cents: total_cents,
        per_person_cents: per_person_cents, deposit_cents: deposit_cents, caution_cents: caution_cents }
    end

    private

    def draft(**options) = @selection.draft(arrival: @selection.pricing_arrival, **options)
    def quote = @quote ||= draft.quote
    def hall_cents = @hall_cents ||= @selection.kitchen? ? draft(kitchen: false).quote.spaces_cents : quote.spaces_cents
    def nights = "#{@selection.nights} #{'nuit'.pluralize(@selection.nights)}"

    # Chaque ligne dit aussi d'où elle vient (`key`), pour le détail du devis.
    def full_package_line
      { key: :full_package, label: "La totale · #{nights}", amount_cents: quote.lodging_only_cents + quote.spaces_cents }
    end

    def lodging_line
      return unless @selection.lodging

      { key: :lodging, label: "#{@selection.lodging.name} · #{nights}", amount_cents: quote.lodging_only_cents }
    end

    def hall_line = { key: :hall, label: Catalog::HALLS[@selection.hall][:name], amount_cents: hall_cents }

    def kitchen_line
      { key: :kitchen, label: "Cuisine professionnelle", amount_cents: quote.spaces_cents - hall_cents } if @selection.kitchen?
    end

    def camping_line
      return if @selection.campers.zero?

      { key: :camping, label: "Tentes · #{@selection.campers} pers. × #{nights}", amount_cents: quote.camping_cents }
    end

    def linen_lines
      { "single_bed" => ["Draps, lit simple", @selection.linen_single], "double_bed" => ["Draps, lit double", @selection.linen_double] }
        .filter_map do |kind, (label, count)|
          { key: :linen, count: count, label: "#{label} · #{count}", amount_cents: Pricing::Catalog.linen_rate(kind).to_i * count } if count.positive?
        end
    end

    def wish_line(wish)
      per_person = wish[:experience].price_cents.to_i.positive?
      { key: :wish, wish: wish, label: [wish[:experience].name, ("#{wish[:people]} pers." if per_person)].compact.join(" · "),
        amount_cents: Pricing::ExperienceLine.amount_cents(wish[:experience], participants: wish[:people]) }
    end
  end
end
