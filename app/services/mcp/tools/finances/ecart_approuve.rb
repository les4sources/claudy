module Mcp
  module Tools
    module Finances
      # L'écart entre les comptes approuvés d'un exercice et le grand livre, dit
      # pareil par la lecture (comptes_annuels) et l'aperçu (comptes_approuves).
      module EcartApprouve
        private

        def ecart_approuve(ecart)
          resultat = ecart.income_rows
          bilan = ecart.balance_rows
          ["", "ÉCART AVEC LE GRAND LIVRE",
           "Résultat approuvé #{euros(ecart.approved_result_cents)} · grand livre #{euros(ecart.ledger_result_cents)} · écart #{euros(ecart.result_gap_cents)}",
           *(resultat + bilan).map { |ligne| ligne_ecart(ligne) },
           ("Aucun compte ne diffère." if (resultat + bilan).empty?),
           ("Bilan approuvé non enregistré : seuls les charges et produits sont comparés." unless ecart.statement.balance_sheet?)].compact
        end

        def ligne_ecart(ligne)
          "  #{ligne.account.code} #{ligne.account.name} · approuvé #{solde_lisible(ligne.approved_cents)} · " \
            "grand livre #{solde_lisible(ligne.ledger_cents)} · écart #{solde_lisible(ligne.gap_cents)}"
        end
      end
    end
  end
end
