module Mcp
  module Tools
    module Finances
      # Comptabilité › Clôture › TVA (VatReturnsController, VatListingsController),
      # en lecture. Préciser le régime d'une pièce et noter un dépôt se font à
      # l'écran.
      class Tva < Base
        include Commun

        tool "tva",
             title: "Déclarations TVA et listing clients",
             description: "La TVA d'une structure assujettie, calculée depuis le grand livre. Défaut : les quatre " \
                          "trimestres de l'année (TVA due, déductible, solde, déposée ou non). `trimestre` : les grilles à " \
                          "recopier dans Intervat, les pièces dont il faut préciser le régime (elles ne comptent dans aucune " \
                          "grille) et chaque pièce comptée. `listing` : les clients assujettis de l'année, à déposer pour le 31 " \
                          "mars. Claudy ne dépose rien : le dépôt se fait dans Intervat, puis se note à l'écran TVA.",
             schema: {
               properties: {
                 entite: ENTITE.merge(description: "Défaut : la première entité assujettie."),
                 annee: { type: "integer", description: "Défaut : l'année en cours." },
                 trimestre: { type: "integer", minimum: 1, maximum: 4 },
                 listing: { type: "boolean" }
               }
             }

        def call(arguments)
          entite = arguments["entite"].present? ? entite!(arguments["entite"]) : LegalEntity.actives.ordered.find_by(vat_regime: "subject")
          raise Error, "Aucune entité n'est assujettie à la TVA." if entite.nil?
          raise Error, "#{entite.name} n'est pas assujettie à la TVA." unless entite.vat_regime == "subject"

          annee = (arguments["annee"].presence || Date.current.year).to_i
          raise Error, "Année illisible." unless annee.between?(2000, 2100)
          return listing(entite, annee) if arguments["listing"]
          return trimestre(entite, annee, arguments["trimestre"].to_i) if arguments["trimestre"].present?

          ["TVA #{annee} · #{entite.name}",
           *::Accounting::Vat::Quarter.of_year(annee).map { |q| resume(::Accounting::Vat::Period.new(entity: entite, quarter: q)) }].join("\n")
        end

        private

        def resume(periode)
          grilles = periode.grids
          attente = periode.pending.size
          "#{periode.quarter.label} · due #{euros(grilles.due_cents)} · déductible #{euros(grilles.deductible_cents)} · #{solde(grilles)} · " \
            "#{etat(periode)}#{" · #{attente} pièce(s) à préciser" if attente.positive?}"
        end

        def solde(grilles)
          cents = grilles.balance_cents
          cents.negative? ? "à récupérer #{euros(-cents)} (grille 72)" : "à payer #{euros(cents)} (grille 71)"
        end

        def etat(periode)
          depot = periode.filed
          return "déposée le #{depot.filed_on}, solde déclaré #{euros(depot.declared_cents)}" if depot

          periode.quarter.over? ? "dépôt pas noté, à déposer et payer pour le #{periode.quarter.due_on}" : "en cours, pour le #{periode.quarter.due_on}"
        end

        def trimestre(entite, annee, numero)
          quarter = ::Accounting::Vat::Quarter.parse("#{annee}-T#{numero}") || raise(Error, "trimestre : de 1 à 4.")
          periode = ::Accounting::Vat::Period.new(entity: entite, quarter: quarter)
          grilles = periode.grids
          comptees = periode.operations.reject(&:needs)
          sortie = ["TVA · #{entite.name}", resume(periode)]
          sortie << "⚠ Grille négative (#{grilles.negative.join(', ')}) : Intervat la refuse, à voir avec la comptable." if grilles.negative.any?
          ::Accounting::Vat::Grids::SECTIONS.each do |titre, numeros|
            presentes = numeros.reject { |n| grilles[n].zero? }
            sortie.push("", titre, *presentes.map { |n| "  [#{n}] #{::Accounting::Vat::Grids::LABELS.fetch(n)} · #{euros(grilles[n])}" }) if presentes.any?
          end
          sortie.push("", "À préciser à l'écran TVA", *periode.pending.map { |o| "  #{piece(o)} · #{o.needs}" }) if periode.pending.any?
          sortie.push("", "Pièces comptées", *comptees.map { |o| "  #{piece(o)} · #{destination(o)}" }) if comptees.any?
          sortie.join("\n")
        end

        def piece(operation)
          entry = operation.entry
          [entry.entry_date, entry.reference, entry.label.to_s.truncate(70), operation.third_party&.name,
           "hors TVA #{euros(operation.base_cents)}", "TVA #{euros(operation.vat_cents)}"].compact.join(" · ")
        end

        def destination(operation)
          return "hors déclaration" if operation.out?

          ["grilles #{operation.grids.to_h.keys.sort.join(', ').presence || 'aucune'}", ("arrivée en retard" if operation.late)].compact.join(" · ")
        end

        def listing(entite, annee)
          liste = ::Accounting::Vat::CustomerListing.new(entity: entite, year: annee)
          repris = liste.listed
          sortie = ["Listing clients TVA #{annee} · #{entite.name} · à déposer pour le #{Date.new(annee + 1, 3, 31)}"]
          sortie << "⚠ #{liste.pending.size} vente(s) attendent leur régime : elles n'y sont pas." if liste.pending.any?
          sortie += liste.rows.map do |row|
            "#{row.third_party&.name || '(sans tiers)'} · #{row.vat_number.presence || 'pas de numéro'} · hors TVA #{euros(row.base_cents)} · " \
              "TVA #{euros(row.vat_cents)} · #{::Accounting::Vat::CustomerListing::STATES.fetch(row.state).downcase}"
          end
          sortie << (repris.any? ? "À reprendre : #{repris.size} client(s) · hors TVA #{euros(repris.sum(&:base_cents))} · TVA #{euros(repris.sum(&:vat_cents))}" : "Aucun client à reprendre : le listing se dépose « néant ».")
          sortie.join("\n")
        end
      end
    end
  end
end
