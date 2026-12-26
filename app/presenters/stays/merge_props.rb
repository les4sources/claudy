module Stays
  # La fusion de séjours en deux temps (components/stays/StayMergeDialog.tsx),
  # depuis l'agenda ou la fiche client : lequel garder, puis ce que donnera la
  # fusion. Rien ne se calcule à l'écran ; l'aperçu vient de `Stays::MergePreview`.
  class MergeProps
    TYPES = %i[lodging space camping van activity meal bar service].freeze
    # D'où vient la demande, pour reconnaître l'original et son doublon.
    ORIGINS = { "reservation" => "Réservé en ligne", "manual" => "Encodé à la main", "ota" => "Airbnb ou Booking", "tally_legacy" => "Importé" }.freeze

    def initialize(view:)
      @view = view
    end

    def setup(stays)
      suggested, reason = view.suggested_merge_target(stays)
      {
        stays: stays.map { |stay| candidate(stay) },
        suggested_id: suggested&.id,
        suggested_reason: view.merge_suggestion_reason(reason),
        different_customers: stays.map(&:customer_id).uniq.size > 1
      }
    end

    def preview(target:, sources:, error: nil)
      result = MergePreview.new(target: target, sources: sources).call
      groups = result.composition.group_by(&:type)
      {
        target: { id: target.id, name: result.customer_name, dates: dates(result.arrival_date, result.departure_date) },
        groups: TYPES.filter_map do |type|
          next if groups[type].blank?

          { label: view.merge_type_label(type),
            items: groups[type].map { |item| { label: item.label, from: (item.origin_stay_id unless item.from_target), amount_cents: item.amount_cents } } }
        end,
        total_cents: result.total_cents,
        paid_cents: result.paid_cents,
        balance_cents: result.balance_cents,
        sources: result.sources.map { |source| { id: source.id, name: source.customer_name } },
        warnings: result.warnings.map(&:message),
        error: error
      }
    end

    private

    attr_reader :view

    def candidate(stay)
      decorated = stay.decorate
      {
        id: stay.id,
        name: view.stay_short_label(stay),
        email: stay.customer&.email.presence,
        dates: decorated.date_range,
        status: decorated.status_pill,
        origin: "#{ORIGINS.fetch(stay.source, 'Arrivé')} le #{view.l(stay.created_at.to_date, format: '%-d %B %Y')}",
        composition: view.stay_composition_summary(stay),
        notes: [("note interne" if view.stay_has_internal_note?(stay)), ("note publique" if view.stay_has_public_note?(stay))].compact,
        total_cents: stay.total_amount_cents.to_i,
        payments: view.stay_payments_summary(stay)
      }
    end

    def dates(from, to)
      return if from.nil? && to.nil?

      [from, to].map { |date| date ? view.l(date, format: "%-d %B %Y") : "?" }.uniq.join(" → ")
    end
  end
end
