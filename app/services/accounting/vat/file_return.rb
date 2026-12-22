module Accounting
  module Vat
    # « J'ai déposé cette déclaration » : fige les grilles et leurs écritures.
    # Claudy ne dépose rien ; le dépôt se fait dans Intervat.
    class FileReturn
      class Refused < StandardError; end

      def initialize(period:, declared_cents: nil, filed_on: nil, user: nil)
        @period = period
        @declared_cents = declared_cents
        @filed_on = filed_on || Date.current
        @user = user
      end

      def run!
        quarter = @period.quarter
        raise Refused, "Cette déclaration est déjà notée comme déposée." if @period.filed?
        raise Refused, "Le trimestre n'est pas fini : il se déclare à partir du #{I18n.l(quarter.ends_on + 1)}." unless quarter.over?
        raise Refused, "La date du dépôt ne peut pas être avant la fin du trimestre, ni dans le futur." \
          unless (quarter.ends_on + 1..Date.current).cover?(@filed_on)
        raise Refused, "Précise d'abord les pièces en attente : elles ne sont comptées dans aucune grille." if @period.pending.any?
        if VatReturn.where(legal_entity: @period.entity).where("period_start > ?", quarter.starts_on).exists?
          raise Refused, "Un trimestre plus récent est déjà noté comme déposé : rouvre-le d'abord."
        end

        VatReturn.create!(
          legal_entity: @period.entity, user: @user, period_start: quarter.starts_on, period_end: quarter.ends_on, filed_on: @filed_on,
          grids: @period.computed_grids.to_h, declared_cents: @declared_cents || @period.computed_grids.balance_cents,
          journal_entry_ids: @period.entry_ids
        )
      end
    end
  end
end
