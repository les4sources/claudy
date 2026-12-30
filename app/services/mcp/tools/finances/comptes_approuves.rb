module Mcp
  module Tools
    module Finances
      # Les comptes approuvés d'un exercice clôturé, compte par compte, montrés
      # dans Comptes annuels à la place du grand livre (Michael, 2026-12-30).
      # Aucune écriture : `Accounting::RecordApprovedStatement`.
      class ComptesApprouves < Ecriture
        include Commun
        include EcartApprouve

        GESTES = %w[enregistrer retirer].freeze
        LIGNES_MAX = 400

        tool "comptes_approuves",
             title: "Enregistrer les comptes approuvés d'un exercice",
             description: "Garde le solde de chaque compte tel que le conseil l'a approuvé, pour un exercice CLÔTURÉ que le " \
                          "grand livre ne redonne pas (années reprises d'un autre logiciel). Ne passe aucune écriture et ne change " \
                          "aucun solde : Comptes annuels montre ces chiffres, avec l'écart. `enregistrer` (défaut) remplace tout ce qui " \
                          "était enregistré pour l'exercice : donne tous les comptes, chacun une fois, avec un solde débiteur OU " \
                          "créditeur. Le bilan attendu est celui d'après l'affectation (le résultat de l'année est au 14) ; sans " \
                          "comptes de classe 1 à 5, seul le compte de résultats est enregistré. `retirer` rend l'exercice au grand " \
                          "livre. N'invente jamais un solde : ils viennent des comptes approuvés. Lire : comptes_annuels.",
             schema: {
               properties: {
                 geste: { type: "string", enum: GESTES, description: "Défaut : enregistrer." },
                 entite: ENTITE,
                 annee: { type: "integer", description: "L'exercice (année de début)." },
                 source: { type: "string", description: "D'où viennent ces comptes (« Winbooks, balance du 31/12/2024 »)." },
                 approuve_le: DATE.merge(description: "Facultatif : la date de l'approbation."),
                 note: { type: "string", description: "Facultatif : ce que le lecteur doit savoir." },
                 lignes: {
                   type: "array", minItems: 1, maxItems: LIGNES_MAX,
                   items: {
                     type: "object", additionalProperties: false,
                     properties: { compte: { type: "string", description: "Le code exact du compte (613004)." }, debit: MONTANT, credit: MONTANT },
                     required: %w[compte]
                   }
                 }
               },
               required: %w[entite annee]
             }

        private

        def planifier(arguments)
          motif!(arguments)
          geste = arguments["geste"].presence || "enregistrer"
          raise Error, "geste : #{GESTES.join(', ')}." unless GESTES.include?(geste)

          exercice = exercice!(arguments)
          geste == "retirer" ? retrait(exercice) : enregistrement(exercice, arguments)
        end

        def exercice!(arguments)
          raise Error, "Donne l'entité." if arguments["entite"].blank?
          raise Error, "Donne l'année." if arguments["annee"].blank?

          entite = entite_meme_inactive!(arguments["entite"])
          entite.fiscal_years.find { |year| year.starts_on.year == arguments["annee"].to_i } ||
            raise(Error, "#{entite.name} n'a pas d'exercice #{arguments['annee']}.")
        end

        def enregistrement(exercice, arguments)
          d = { geste: "enregistrer", exercice: exercice.id, source: arguments["source"].to_s.strip.first(250),
                approuve_le: date_ou_nil(arguments["approuve_le"], "approuve_le"), note: arguments["note"].to_s.strip.first(1_000),
                soldes: soldes!(arguments["lignes"]) }
          # Lu AVANT de simuler : l'aperçu enregistre pour de faux.
          avant = etat(exercice)
          Plan.new(resume: simuler { resume(exercice, enregistrer(d)) }.join("\n"),
                   empreinte: [d.except(:approuve_le), d[:approuve_le]&.iso8601, avant], donnees: d)
        end

        # { id du compte => centimes, débit positif }. Un compte désactivé ou
        # retiré du plan depuis garde sa place dans des comptes passés.
        def soldes!(lignes)
          lignes = Array(lignes)
          raise Error, "Donne les soldes (lignes)." if lignes.empty?
          raise Error, "#{LIGNES_MAX} comptes au plus." if lignes.size > LIGNES_MAX

          codes = lignes.map { |ligne| ligne["compte"].to_s.strip }
          doubles = codes.tally.select { |_, fois| fois > 1 }.keys
          raise Error, "Donné deux fois : #{doubles.join(', ')}." if doubles.any?

          comptes = GeneralAccount.with_deleted { GeneralAccount.where(code: codes).order(Arel.sql("deleted_at NULLS LAST")).index_by(&:code) }
          inconnus = codes - comptes.keys
          raise Error, "Absents du plan comptable : #{inconnus.join(', ')}. Rien n'est enregistré : crée-les, ou donne le bon code." if inconnus.any?

          lignes.each_with_index.to_h { |ligne, i| [comptes.fetch(codes[i]).id, solde!(ligne, codes[i])] }
        end

        def solde!(ligne, code)
          raise Error, "#{code} : donne un débit OU un crédit." if ligne["debit"].present? == ligne["credit"].present?

          ligne["debit"].present? ? cents!(ligne["debit"], code) : -cents!(ligne["credit"], code)
        end

        def resume(exercice, comptes)
          lecture = ::Accounting::AnnualAccounts.new(FiscalYear.find(exercice.id))
          ["Comptes approuvés de #{ligne_exercice(exercice)}",
           ("Remplace ceux enregistrés le #{exercice.approved_statement.created_at.to_date} (gardés dans l'historique)." if exercice.approved_statement),
           "Source : #{comptes.source}#{" · approuvés le #{comptes.approved_on}" if comptes.approved_on}",
           ("Note : #{comptes.note}" if comptes.note.present?),
           "#{comptes.approved_balances.size} comptes · résultat #{euros(lecture.result_cents)}" \
           "#{" · actif #{euros(lecture.total_assets_cents)} · passif #{euros(lecture.total_liabilities_cents)}" if lecture.balance_sheet?}",
           *lecture.warnings.map { |w| "⚠ #{w}" },
           *ecart_approuve(lecture.gap_for(lecture.fiscal_year)),
           "", "Aucune écriture n'est passée : le grand livre ne change pas.", "Motif : #{@motif}"].compact
        end

        def retrait(exercice)
          raise Error, "L'exercice #{exercice.label} n'a pas de comptes approuvés enregistrés." if exercice.approved_statement.nil?

          Plan.new(resume: "Retirer les comptes approuvés de #{ligne_exercice(exercice)} : Comptes annuels relira le grand livre.\nMotif : #{@motif}",
                   empreinte: ["retirer", etat(exercice)], donnees: { geste: "retirer", exercice: exercice.id })
        end

        def etat(exercice) = [etat_de(exercice), exercice.approved_statement && etat_de(exercice.approved_statement)]

        def appliquer(plan)
          d = plan.donnees
          if d[:geste] == "retirer"
            exercice = FiscalYear.find(d[:exercice])
            exercice.approved_statement.soft_delete!
            return "Comptes approuvés de #{exercice.label} retirés : Comptes annuels relit le grand livre."
          end

          comptes = enregistrer(d)
          "Comptes approuvés de #{comptes.fiscal_year.label} enregistrés : #{comptes.approved_balances.size} comptes."
        end

        def enregistrer(d)
          comptes = GeneralAccount.with_deleted { GeneralAccount.where(id: d[:soldes].keys).index_by(&:id) }
          metier! do
            ::Accounting::RecordApprovedStatement.new(
              fiscal_year: FiscalYear.find(d[:exercice]), balances: d[:soldes].transform_keys { |id| comptes.fetch(id) },
              source: d[:source], approved_on: d[:approuve_le], note: d[:note]
            ).run!
          end
        end
      end
    end
  end
end
