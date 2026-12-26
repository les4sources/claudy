module Reservations
  # La règle de la nuit de week-end seule (epic #260, décision 3, élargie par
  # Michael le 2026-12-26).
  #
  # Le week-end, un gîte se loue par paire (vendredi + samedi), TOUTE L'ANNÉE. La
  # vente à l'unité du 15 novembre au 14 mars n'existe plus. Le JS du calendrier
  # cascade vendredi ↔ samedi, mais il ne peut rien sur un séjour d'une seule
  # nuit : c'est ici que la demande est refusée.
  #
  # Un seul endroit dit la règle, pour que le refus du Builder, le message du
  # devis live et le bouton bloqué du funnel racontent exactement la même chose.
  module WeekendNightRule
    module_function

    # Les nuits de week-end orphelines d'un draft, dans l'ordre.
    def orphans(draft)
      return [] if draft.nil?

      PricingModel.new(draft).orphan_weekend_nights.sort
    end

    def violated?(draft) = orphans(draft).any?

    def message_for(draft)
      found = orphans(draft)
      return nil if found.empty?

      message(found)
    end

    # On nomme la nuit qui MANQUE, pas celle qui gêne : un vendredi orphelin
    # appelle le samedi qui suit, un samedi orphelin le vendredi qui précède.
    def message(orphan_nights)
      missing = orphan_nights.map { |night|
        Pricing::LodgingGrid.weekend_partner(night)
      }.uniq.map { |night| night_label(night) }.to_sentence

      "Le week-end, les gîtes se louent 2 nuits minimum (vendredi + samedi). " \
        "Ajoutez la nuit du #{missing} " \
        "ou choisissez d'autres dates."
    end

    # « samedi 17 octobre 2026 » — le jour de la semaine EN PREMIER : c'est lui
    # que le client cherche quand on lui parle de vendredi et de samedi.
    def night_label(night)
      "#{I18n.l(night, format: '%A').downcase} #{I18n.l(night, format: :long).strip}"
    end
  end
end
