module Accounting
  module Vat
    # Une pièce lue pour la TVA : ce qu'elle vend ou achète hors TVA, la TVA
    # que le grand livre en a retenue, et les grilles où elle va.
    #
    # `bases` : pour une vente, le hors TVA par taux (21, 12, 6, 0) ; pour un
    # achat, par grille (« 81 », « 82 », « 83 »). `nature` : `normal`,
    # `credit_note`, ou `regularisation` (la contre-passation d'une pièce déjà
    # déclarée). `needs` : ce qu'une personne doit préciser, nil si rien.
    class Operation
      REVERSE_RATE = 21
      SALE_GRIDS = { "reverse_charge" => "45", "eu_services" => "44", "eu_goods" => "46", "exempt" => "47", "exempt_no_deduction" => "00" }.freeze
      RATE_GRIDS = { 6 => "01", 12 => "02", 21 => "03" }.freeze
      # Achats dont NOUS devons la TVA : la grille de la base, celle de la taxe.
      REVERSE_GRIDS = { "eu_goods" => %w[86 55], "eu_services" => %w[88 55], "reverse_charge" => %w[87 56],
                        "foreign_services" => %w[87 56], "import" => %w[87 57] }.freeze
      EU = %w[eu_goods eu_services].freeze

      attr_reader :entry, :kind, :nature, :bases, :vat_cents, :third_party, :treatment, :needs, :late

      def initialize(entry:, kind:, nature:, bases:, vat_cents:, third_party:, treatment:, needs:, late: false)
        @entry = entry
        @kind = kind
        @nature = nature
        @bases = bases
        @vat_cents = vat_cents
        @third_party = third_party
        @treatment = treatment
        @needs = needs
        @late = late
      end

      def sale? = kind == :sale
      def credit_note? = nature == :credit_note
      def out? = treatment == "out"
      def base_cents = bases.values.sum
      def choices = sale? ? VatTreatment::SALES : VatTreatment::PURCHASES

      def grids
        return Grids.new if out? || needs
        return regularisation if nature == :regularisation

        Grids.new(sale? ? sale_grids : purchase_grids)
      end

      # Le hors TVA et la TVA d'une vente faite en Belgique : ce que compte le
      # listing annuel des clients.
      def domestic
        return [0, 0] if !sale? || out? || needs || (treatment && treatment != "reverse_charge" && !treatment.start_with?("rate_"))

        untaxed = treatment ? 0 : bases.fetch(0, 0)
        [base_cents - untaxed, vat_cents]
      end

      private

      def sale_grids
        grids = Hash.new(0)
        rates = treatment&.start_with?("rate_") ? { treatment.delete_prefix("rate_").to_i => base_cents } : bases
        rates.each do |rate, cents|
          next if cents.zero?

          grid = RATE_GRIDS[rate] || SALE_GRIDS.fetch(treatment)
          next grids[grid] += cents unless credit_note?

          grids[%w[44 46].include?(grid) ? "48" : "49"] -= cents
        end
        credit_note? ? grids["64"] -= vat_cents : grids["54"] += vat_cents
        grids
      end

      def purchase_grids
        grids = Hash.new(0).merge(bases)
        return reverse_purchase(grids) if REVERSE_GRIDS.key?(treatment)

        if credit_note?
          grids["85"] -= base_cents
          grids["63"] -= vat_cents
        else
          grids["59"] += vat_cents
        end
        grids
      end

      # La TVA que nous devons ET que nous déduisons : elle s'annule, mais les
      # deux côtés se déclarent. Une note de crédit défait les deux d'un coup.
      def reverse_purchase(grids)
        base_grid, vat_grid = REVERSE_GRIDS.fetch(treatment)
        if credit_note?
          grids[EU.include?(treatment) ? "84" : "85"] -= base_cents
          return grids
        end

        vat = (base_cents * REVERSE_RATE).quo(100).round
        grids[base_grid] += base_cents
        grids[vat_grid] += vat
        grids["59"] += vat
        grids
      end

      # Défaire une pièce déjà déclarée : la taxe seulement, dans la grille de
      # régularisation du bon côté.
      def regularisation
        owed = sale? ? vat_cents : -vat_cents
        Grids.new(owed.positive? ? { "61" => owed } : { "62" => -owed })
      end
    end
  end
end
