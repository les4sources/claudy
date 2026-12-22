module Accounting
  # Contre-passe une opération diverse fausse (Michael, 2026-12-22), à la date
  # où on la corrige. L'écriture et sa contre-passation restent toutes deux au
  # grand livre : l'erreur ET sa correction se relisent.
  #
  # Une opération déjà extournée ne se contre-passe pas seule : il resterait
  # l'extourne d'une opération qui n'existe plus. On contre-passe d'abord
  # l'extourne.
  class ReverseManualEntry
    def initialize(manual_entry:, entry_date:, reason:, user: nil, whodunnit: nil)
      @manual_entry = manual_entry
      @entry = manual_entry.journal_entry
      @entry_date = entry_date
      @reason = reason.to_s.strip
      @user = user
      @whodunnit = whodunnit
    end

    def run!
      errors = {}
      errors["reason"] = "Dis pourquoi tu contre-passes cette opération." if @reason.blank?
      errors["entry_date"] = "Donne la date de la contre-passation." if @entry_date.blank?
      errors["base"] = "Cette opération n'est pas au grand livre." if @entry.blank?
      errors["base"] ||= "Cette opération est déjà contre-passée." if @entry&.reversal.present?
      if (extourne = @manual_entry.extourne) && !extourne.reversed?
        errors["base"] ||= "Elle est extournée (#{extourne.reference}) : contre-passe d'abord l'extourne."
      end
      check_date(errors) if errors.empty?
      raise PostManualEntry::Refused, errors if errors.any?

      ReverseEntry.new(journal_entry: @entry, entry_date: @entry_date,
                       label: "Contre-passation — #{@manual_entry.label}".first(250),
                       whodunnit: @whodunnit || [@user&.email, "contre-passation OD — #{@reason}"].compact.join(" : ").first(250)).run!
    end

    private

    def check_date(errors)
      year = @manual_entry.legal_entity.fiscal_year_for(@entry_date)
      if year.blank?
        errors["entry_date"] = "Aucun exercice ne couvre le #{I18n.l(@entry_date, format: :long)}."
      elsif year.closed?
        errors["entry_date"] = "L'exercice #{year.label} est clôturé : choisis une date dans un exercice ouvert."
      elsif @entry_date < @entry.entry_date
        errors["entry_date"] = "Une contre-passation ne précède pas l'opération qu'elle annule."
      end
    end
  end
end
