# frozen_string_literal: true

module Kitchen
  # Un séjour qu'on choisit dans le formulaire de cuisine : le nom d'abord, puis
  # de quoi distinguer deux séjours du même client fidèle (les dates) et
  # confirmer qu'on tient le bon dossier (le groupe et le contact). Avec ses
  # deux dates, il apporte les jours de la grille.
  class StayChoice
    def initialize(stay, helpers:)
      @stay = stay
      @helpers = helpers
    end

    def to_h
      customer = @stay.customer
      { id: @stay.id,
        label: @helpers.stay_choice_label(@stay),
        group: customer&.organization_name.presence,
        contact: [customer&.email, customer&.phone].compact_blank.join(" · "),
        days: days }
    end

    private

    # Du jour d'arrivée au jour de départ INCLUS : le départ porte un midi.
    # Vide sans les deux dates : on saisit alors une date et un moment uniques.
    def days
      from, to = @stay.arrival_date, @stay.departure_date
      return [] if from.blank? || to.blank? || to < from

      (from..to).map do |day|
        { date: day.iso8601, weekday: I18n.l(day, format: "%a").delete("."), short: I18n.l(day, format: "%-d/%-m"),
          label: I18n.l(day, format: "%A %-d %B"),
          edge: ("arrivée" if day == from) || ("départ" if day == to) }
      end
    end
  end
end
