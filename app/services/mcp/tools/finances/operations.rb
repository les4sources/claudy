module Mcp
  module Tools
    module Finances
      # Ce que partagent la lecture et l'écriture des opérations diverses.
      module Operations
        private

        def operation!(reference)
          texte = reference.to_s.strip
          raise Base::Error, "Donne l'opération (#id, rendu par operations_diverses)." if texte.empty?

          ManualEntry.includes(:legal_entity, :user, journal_entry: :fiscal_year).find_by(id: id!(texte, "opération")) ||
            raise(Base::Error, "Aucune opération diverse ##{texte.delete('#')}.")
        end

        def ligne_operation(operation)
          "Opération ##{operation.id} · #{operation.reference} · #{operation.entry_date} · #{operation.legal_entity.name} · " \
            "#{operation.label} · #{euros(operation.total_cents)}#{etat_operation(operation)}"
        end

        def etat_operation(operation)
          return " · CONTRE-PASSÉE (#{operation.reversal.reference})" if operation.reversed?

          extourne = operation.extourne
          return " · extournée par l'opération ##{extourne.id} (#{extourne.reference})" if extourne

          operation.extourne? ? " · extourne de #{operation.extourne_of&.reference}" : ""
        end

        def lignes_ecriture(entry)
          entry.journal_lines.includes(:general_account, :third_party, :team).order(:id).map do |l|
            sens = l.debit_cents.positive? ? "débit #{euros(l.debit_cents)}" : "crédit #{euros(l.credit_cents)}"
            ["  #{l.general_account}", sens, l.third_party&.name, ("pôle #{l.team.name}" if l.team), ("« #{l.label} »" if l.label.present?)].compact.join(" · ")
          end
        end
      end
    end
  end
end
