module Mcp
  module Tools
    module Finances
      # Comptabilité › Livres › Opérations diverses (ManualEntriesController
      # #index, #show), et ce qu'il reste à extourner de l'à-nouveau.
      class OperationsDiverses < Base
        include Commun
        include Operations

        LIMITE = 100

        tool "operations_diverses",
             title: "Opérations diverses",
             description: "Les opérations diverses passées à la main au grand livre (régularisations de fin d'année, " \
                          "extournes, reclassements, provisions), de date à date (défaut : l'année civile), avec leur état " \
                          "(extournée, contre-passée). `operation` : le détail d'une seule, ligne par ligne, avec son motif. " \
                          "`regularisations` : les comptes 490 à 493 de l'à-nouveau de l'exercice qui couvre `du`, en miroir, " \
                          "prêts à extourner avec operation_diverse ; il manque leur contrepartie (la charge ou le produit), à " \
                          "demander à l'utilisateur.",
             schema: {
               properties: {
                 operation: { type: %w[integer string], description: "Identifiant de l'opération (#12)." },
                 entite: ENTITE.merge(description: "Facultatif : une seule entité. Défaut pour `regularisations` : la fondation."),
                 du: DATE, au: DATE,
                 regularisations: { type: "boolean" }
               }
             }

        def call(arguments)
          return detail(operation!(arguments["operation"])) if arguments["operation"].present?

          entite = arguments["entite"].present? ? entite!(arguments["entite"]) : nil
          du, au = periode!(arguments)
          return regularisations(entite || LegalEntity.actives.find_by!(form: "foundation"), du) if arguments["regularisations"]

          scope = ManualEntry.ordered.includes(:legal_entity, journal_entry: %i[fiscal_year reversal]).where(entry_date: du..au)
          scope = scope.where(legal_entity: entite) if entite
          total = scope.count
          titre = "Opérations diverses du #{du} au #{au}#{" · #{entite.name}" if entite}"
          return "#{titre} : aucune." if total.zero?

          [titre, *scope.limit(LIMITE).map { |o| ligne_operation(o) },
           ("… #{total - LIMITE} de plus : resserre la période." if total > LIMITE)].compact.join("\n")
        end

        private

        def detail(operation)
          [ligne_operation(operation), "Motif : #{operation.reason}",
           "Passée par #{operation.user&.display_name || 'inconnu'}#{" · pièce jointe : #{operation.piece.filename}" if operation.piece.attached?}",
           *(operation.journal_entry ? lignes_ecriture(operation.journal_entry) : ["Pas au grand livre."])].join("\n")
        end

        def regularisations(entite, date)
          service = ::Accounting::OpeningRegularisations.new(entity: entite, date: date)
          lignes = service.lines
          if lignes.empty?
            return "#{entite.name} : aucun compte de régularisation (490 à 493) à extourner dans l'à-nouveau d'un exercice ouvert au #{date}."
          end

          comptes = GeneralAccount.where(id: lignes.map(&:account_id)).index_by(&:id)
          tiers = ThirdParty.where(id: lignes.filter_map(&:third_party_id)).index_by(&:id)
          reste = lignes.sum { |l| l.debit_cents - l.credit_cents }
          ["#{entite.name} · extourne des régularisations de l'à-nouveau, à dater du #{service.date}",
           *lignes.map do |l|
             sens = l.debit_cents.positive? ? "débit #{euros(l.debit_cents)}" : "crédit #{euros(l.credit_cents)}"
             ["  #{comptes[l.account_id]}", sens, tiers[l.third_party_id]&.name].compact.join(" · ")
           end,
           "Contrepartie à donner : #{reste.negative? ? 'débit' : 'crédit'} #{euros(reste.abs)} au total, sur les charges ou produits d'origine.",
           "Vérifie d'abord qu'une opération diverse ne les a pas déjà extournés (operations_diverses, même période)."].join("\n")
        end
      end
    end
  end
end
