module CarrierStatements
  # Génère un relevé en BROUILLON pour un porteur et une période (epic #244,
  # phase 3). Générer n'engage rien : c'est une proposition qu'on relit avant
  # d'émettre. Par défaut, le trimestre civil précédent — la cadence que l'epic
  # a retenue.
  class Generate < ServiceBase
    class NothingToReport < StandardError; end
    class AlreadyDrafted < StandardError; end

    attr_reader :statement

    def self.default_period(today = Date.current)
      quarter_start = Date.new(today.year, ((today.month - 1) / 3) * 3 + 1, 1)
      previous = quarter_start - 1.day
      [previous.beginning_of_quarter, previous.end_of_quarter]
    end

    def initialize(human:, period_from: nil, period_to: nil, whodunnit: nil)
      @human = human
      default_from, default_to = self.class.default_period
      @period_from = period_from || default_from
      @period_to = period_to || default_to
      @whodunnit = whodunnit
      @report_errors = false
    end

    def run = catch_error(context: { human_id: @human.id }) { run! }

    def run!
      existing = CarrierStatement.draft.find_by(human: @human)
      raise AlreadyDrafted, "Ce porteur a déjà un relevé en brouillon : relis-le ou supprime-le." if existing

      selection = Selection.new(human: @human, period_from: @period_from, period_to: @period_to)
      raise NothingToReport, "Aucune prestation tenue ni repas servi à relever sur cette période." unless selection.any?

      PaperTrail.request(whodunnit: @whodunnit || "carrier_statement") do
        CarrierStatement.transaction do
          @statement = CarrierStatement.create!(
            human: @human, third_party: @human.carrier_payee,
            period_from: @period_from, period_to: @period_to, status: "draft"
          ) { |statement| statement.freeze_vat_rate }

          selection.bookings.each do |booking|
            @statement.carrier_statement_lines.create!(
              experience_booking: booking,
              fee_cents: booking.carrier_fee_cents.to_i,
              label: self.class.label_for(booking),
              occurred_on: booking.experience_availability&.available_on
            )
          end

          selection.meals.each do |order|
            @statement.carrier_statement_lines.create!(
              meal_order: order, fee_cents: order.cook_fee_effective_cents,
              label: self.class.meal_label(order), occurred_on: order.date
            )
          end

          @statement.recompute_total
          @statement.save!
        end
      end

      @statement
    end

    # « Repas du soir · Ferme du Pré · 12 pers. »
    def self.meal_label(order)
      kind = order.label.sub(/ \(.*\)\z/, "")
      kind = "#{kind} du #{order.moment_label.downcase}" if order.kind == "repas" && %w[midi soir].include?(order.moment)
      [kind, order.client_label, "#{order.people} pers."].join(" · ")
    end

    # Une prestation raccourcie ou allongée le dit sur le relevé : le porteur
    # comprend pourquoi le montant n'est pas celui de d'habitude.
    def self.label_for(booking)
      name = booking.experience&.name
      return name unless booking.duration_adjusted?

      standard = ExperienceBooking.format_duration(booking.standard_duration_minutes)
      "#{name} (#{booking.effective_duration}#{", durée standard #{standard}" if standard})"
    end
  end
end
