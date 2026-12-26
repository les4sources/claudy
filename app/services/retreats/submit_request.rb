module Retreats
  # Enregistre une demande de mise au vert : le séjour en attente par le même
  # moteur que /reservation (`Reservations::Builder`), puis les activités en
  # SOUHAITS, que Malau place après avoir appelé le porteur, et la caution du
  # disc-golf. Le reste (souplesse, facilitateur·rice, projet du groupe) va dans
  # la note interne (Michael, 2026-12-22). Tout ou rien.
  class SubmitRequest
    attr_reader :stay, :errors

    def initialize(selection)
      @selection = selection
      @errors = {}
    end

    def run
      draft = @selection.draft
      billing = Reservations::BillingCheck.new(draft, tu: tu?)
      billing.valid?
      @errors = @selection.errors.merge(billing.errors)
      return false if @errors.any?

      draft.request_note = note
      ActiveRecord::Base.transaction do
        builder = Reservations::Builder.new(draft: draft)
        unless builder.run
          @errors = { base: builder.error_message }
          raise ActiveRecord::Rollback
        end
        @stay = builder.stay
        add_wishes
        add_caution
        quote&.update!(stay: @stay)
      end
      @errors.empty?
    end

    private

    def tu? = false

    # La série de devis où chercher (`RetreatQuote#kind`).
    def kind = "retreat"

    # La demande qui suit un devis : Malau doit savoir quel prix a été remis.
    def quote
      @quote ||= RetreatQuote.find_by(kind: kind, token: @selection.text("quote")) if @selection.text("quote")
    end

    def quote_note
      return unless quote

      total = ActiveSupport::NumberHelper.number_to_currency(quote.document["total_cents"].to_i / 100.0, unit: "€", format: "%n %u", separator: ",", delimiter: " ")
      "Fait suite au devis #{quote.number} : #{total}, valable jusqu'au #{I18n.l(quote.valid_until, format: '%-d %B %Y')}"
    end

    def add_wishes
      @selection.wishes.each do |wish|
        @stay.activity_wishes.create!(
          experience: wish[:experience], participants: wish[:people], starts_at: wish[:starts_at],
          wished_on: (@selection.arrival + wish[:day] if wish[:day] && !@selection.flexible?)
        )
      end
    end

    def add_caution
      return unless @selection.disc?

      @stay.cautions.create!(label: "Matériel de disc-golf", amount_cents: Catalog::DISC_CAUTION_CENTS)
    end

    def note
      formula = @selection.formula
      [
        "Mise au vert : #{formula.title}, #{hour(formula.starts)} → #{hour(formula.ends)}",
        quote_note, dates_note,
        ("Organisation : #{@selection.organization_type}" if @selection.organization_type),
        group_note, facilitator_note, hall_note,
        ("Repas souhaités : #{Catalog::MEALS.values_at(*@selection.meals).join(', ')}" if @selection.meals.any?),
        ("Leur projet : #{@selection.text('project').truncate(4_000)}" if @selection.text("project"))
      ].compact.join("\n")
    end

    def dates_note
      if @selection.flexible?
        wanted = @selection.months.map { |month| I18n.l(month, format: "%B %Y") }.join(", ")
        moment = Catalog::MOMENTS[@selection.moment].downcase unless @selection.overnight?
        "⚠️ DATES À PROPOSER : le groupe est flexible (#{[wanted, moment].compact.join(' · ')}). " \
          "Le séjour est posé provisoirement au premier créneau libre."
      elsif @selection.margin.positive?
        "Souplesse sur les dates : ± #{@selection.margin} #{'jour'.pluralize(@selection.margin)}"
      end
    end

    def group_note
      return unless @selection.overnight?

      "#{@selection.people} personnes, dont #{@selection.sleepers} qui dorment sur place"
    end

    def facilitator_note
      return unless @selection.facilitator?

      "Un·e facilitateur·rice dort sur place, #{@selection.tiny_house ? 'dans la tiny house' : 'au gîte avec le groupe'}"
    end

    # La salle est réservée toute la journée d'arrivée, mais le groupe n'arrive
    # qu'à 16h : l'équipe peut le savoir.
    def hall_note
      return unless @selection.overnight?

      "Salle le jour d'arrivée : à partir de la fin d'après-midi"
    end

    def hour(time) = "#{time.to_i}h"
  end
end
