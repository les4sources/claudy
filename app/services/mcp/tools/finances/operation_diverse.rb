module Mcp
  module Tools
    module Finances
      # Comptabilité › Livres › Opérations diverses (ManualEntriesController
      # #create, #extourne, #reverse), par les mêmes services que l'écran. La
      # pièce justificative se joint dans Claudy.
      class OperationDiverse < Ecriture
        include Commun
        include Operations

        GESTES = %w[passer extourner contre_passer].freeze
        LIGNES_MAX = 60

        tool "operation_diverse",
             title: "Passer, extourner ou contre-passer une opération diverse",
             description: "Une écriture libre au journal Opérations diverses, pour ce qui n'a pas de document : " \
                          "régularisation de fin d'année, provision, reclassement d'un compte d'attente. `motif` obligatoire. " \
                          "`passer` (défaut) : `entite`, `date`, `libelle` et `lignes` équilibrées (compte par son code, un débit " \
                          "OU un crédit, tiers et pôle facultatifs) ; `extourner` avec `passer` pose aussi l'extourne au 1er " \
                          "jour de l'exercice suivant. Geste `extourner` : referme une régularisation juste, au 1er jour de " \
                          "l'exercice suivant. Geste `contre_passer` : annule une opération fausse, à `date` (défaut " \
                          "aujourd'hui). Refusés : les comptes de trésorerie reliés à une banque ou une caisse (leurs mouvements " \
                          "viennent des relevés), les comptes 69 et 79 (la clôture les passe), un exercice clôturé. N'invente " \
                          "jamais un compte ni un montant : demande-les, ou lis-les (referentiel_comptable, grand_livre).",
             schema: {
               properties: {
                 geste: { type: "string", enum: GESTES, description: "Défaut : passer." },
                 operation: { type: %w[integer string], description: "Pour extourner ou contre-passer : l'opération (#12, rendu par operations_diverses)." },
                 entite: ENTITE.merge(description: "Pour passer : l'entité qui porte l'opération."),
                 date: DATE.merge(description: "Date de l'opération, ou de la contre-passation."),
                 libelle: { type: "string", description: "Ce que l'opération est (« Charges à reporter, assurance 2027 »)." },
                 lignes: {
                   type: "array", minItems: 2, maxItems: LIGNES_MAX,
                   items: {
                     type: "object", additionalProperties: false,
                     properties: {
                       compte: COMPTE_GENERAL,
                       debit: MONTANT, credit: MONTANT,
                       tiers: { type: "string", description: "Facultatif : code, nom ou partie du nom du tiers. À donner sur un compte 40 ou 44." },
                       pole: POLE,
                       libelle: { type: "string", description: "Facultatif : le libellé de cette ligne." }
                     },
                     required: %w[compte]
                   }
                 },
                 extourner: { type: "boolean", description: "Avec `passer` : poser aussi l'extourne au 1er jour de l'exercice suivant." }
               }
             }

        private

        def planifier(arguments)
          motif!(arguments)
          geste = arguments["geste"].presence || "passer"
          raise Error, "geste : #{GESTES.join(', ')}." unless GESTES.include?(geste)
          return passation(arguments) if geste == "passer"

          operation = operation!(arguments["operation"])
          geste == "extourner" ? extourne(operation) : contre_passation(operation, arguments)
        end

        def passation(arguments)
          raise Error, "Donne l'entité." if arguments["entite"].blank?
          raise Error, "Donne la date." if arguments["date"].blank?

          d = { geste: "passer", entite: entite!(arguments["entite"]).id, date: date!(arguments["date"], "date"),
                libelle: arguments["libelle"].to_s.strip.first(250), extourner: arguments["extourner"] ? true : false,
                lignes: Array(arguments["lignes"]).each_with_index.map { |ligne, i| ligne_saisie!(ligne, i + 1) } }
          resume = simuler { passer(d).then { |operations| [*apercu_operations(operations), *avertissements(operations.first)] } }
          # Le dernier #id de l'entité entre dans la signature : le même code,
          # rejoué, ne passe pas l'opération une seconde fois.
          Plan.new(resume: resume.join("\n"),
                   empreinte: [d.except(:date), d[:date].iso8601, ManualEntry.where(legal_entity_id: d[:entite]).maximum(:id)], donnees: d)
        end

        def ligne_saisie!(ligne, numero)
          ou = "Ligne #{numero}"
          if ligne["debit"].present? == ligne["credit"].present?
            raise Error, "#{ou} : donne un débit OU un crédit, jamais les deux ni aucun."
          end

          { account_id: compte_general!(ligne["compte"]).id,
            debit_cents: ligne["debit"].present? ? cents!(ligne["debit"], ou) : 0,
            credit_cents: ligne["credit"].present? ? cents!(ligne["credit"], ou) : 0,
            third_party_id: ligne["tiers"].present? ? tiers_par_code_ou_nom!(ligne["tiers"]).id : nil,
            team_id: ligne["pole"].present? ? pole!(ligne["pole"]).id : nil,
            label: ligne["libelle"].to_s.strip.first(250).presence }
        end

        def tiers_par_code_ou_nom!(reference)
          ThirdParty.actives.find_by(code: reference.to_s.strip) || tiers!(reference)
        end

        def extourne(operation)
          d = { geste: "extourner", id: operation.id }
          resume = simuler { ["Extourner #{ligne_operation(operation)}", *apercu_operations(extourner(d))] }
          Plan.new(resume: resume.join("\n"), empreinte: [d, etat_operation(operation)], donnees: d)
        end

        def contre_passation(operation, arguments)
          date = date_ou_nil(arguments["date"], "date") || [Date.current, operation.entry_date].max
          d = { geste: "contre_passer", id: operation.id, date: date }
          entry = simuler { contre_passer(d).tap { |miroir| miroir.journal_lines.load } }
          Plan.new(resume: ["Contre-passer #{ligne_operation(operation)}",
                            "Annulée au #{entry.entry_date} : les mêmes lignes, débits et crédits inversés. Les deux écritures restent au grand livre.",
                            *arret_du_mois(date)].join("\n"),
                   empreinte: [d.except(:date), date.iso8601, etat_operation(operation)], donnees: d)
        end

        def appliquer(plan)
          d = plan.donnees
          case d[:geste]
          when "passer" then ["Passé au grand livre :", *passer(d).map { |o| ligne_operation(o) }].join("\n")
          when "extourner" then "Extourne passée :\n#{extourner(d).map { |o| ligne_operation(o) }.join("\n")}"
          else "Contre-passée : #{contre_passer(d).reference}."
          end
        end

        # L'opération, puis son extourne quand elle est demandée.
        def passer(d)
          comptable! do
            operation = ::Accounting::PostManualEntry.new(
              legal_entity: LegalEntity.find(d[:entite]), entry_date: d[:date], label: d[:libelle], reason: @motif,
              lines: d[:lignes], user: user, whodunnit: whodunnit
            ).run!
            d[:extourner] ? [operation, *extourner({ id: operation.id })] : [operation]
          end
        end

        def extourner(d)
          comptable! { [::Accounting::ExtourneManualEntry.new(manual_entry: ManualEntry.find(d[:id]), user: user, whodunnit: whodunnit).run!] }
        end

        def contre_passer(d)
          comptable! do
            ::Accounting::ReverseManualEntry.new(manual_entry: ManualEntry.find(d[:id]), entry_date: d[:date], reason: @motif,
                                                 user: user, whodunnit: whodunnit).run!
          end
        end

        # Le service refuse champ par champ : Claude reçoit tous les refus d'un
        # coup, la ligne dite par son numéro.
        def comptable!(&bloc)
          bloc.call
        rescue ::Accounting::PostManualEntry::Refused => e
          raise Error, e.errors.map { |cle, message| cle =~ /\Alines\.(\d+)/ ? "Ligne #{Regexp.last_match(1).to_i + 1} : #{message}" : message }.uniq.join("\n")
        end

        def apercu_operations(operations)
          operations.flat_map do |operation|
            ["#{operation.extourne? ? 'Extourne' : 'Opération'} au #{operation.entry_date} · #{operation.legal_entity.name} · " \
             "exercice #{operation.journal_entry.fiscal_year.label} · #{operation.label}",
             *lignes_ecriture(operation.journal_entry), "  Total : #{euros(operation.total_cents)} de chaque côté", effet_resultat(operation)]
          end + ["Motif : #{@motif}"]
        end

        def effet_resultat(operation)
          effet = -operation.journal_entry.journal_lines.includes(:general_account).select { |l| [6, 7].include?(l.general_account.klass) }.sum(&:signed_cents)
          return "  Le résultat de l'exercice ne change pas." if effet.zero?

          "  Le résultat #{operation.journal_entry.fiscal_year.label} #{effet.positive? ? 'augmente' : 'diminue'} de #{euros(effet.abs)}."
        end

        def avertissements(operation)
          jumelles = ManualEntry.where(legal_entity_id: operation.legal_entity_id, entry_date: operation.entry_date)
                                .where.not(id: operation.id).includes(:journal_entry)
                                .select { |autre| autre.total_cents == operation.total_cents && !autre.reversed? }
          sans_tiers = operation.journal_entry.journal_lines.includes(:general_account)
                                .select { |l| l.third_party_id.nil? && l.general_account.code.start_with?("400", "440") }
          [*arret_du_mois(operation.entry_date),
           *jumelles.map { |autre| "⚠ Même date et même montant que l'opération ##{autre.id} (#{autre.label}) : est-ce un doublon ?" },
           ("⚠ Ligne #{sans_tiers.map { |l| l.general_account.code }.uniq.join(', ')} sans tiers : elle ne pourra pas se lettrer." if sans_tiers.any?)].compact
        end

        def arret_du_mois(date) = ::Accounting::PostManualEntry.warnings(date).map { |w| "⚠ #{w}" }
      end
    end
  end
end
