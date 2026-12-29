module Mcp
  module Tools
    module Cuisine
      # Inscrire des services déjà servis, ou corriger des services passés, que
      # `commander_prestations` et `modifier_prestation` refusent. Un lot, un
      # seul accord : `Kitchen::RecordPastMeals`, sans email, séjours intacts.
      class ReprendrePrestations < Ecriture
        include Commun

        LIMITE = 60

        tool "reprendre_prestations",
             title: "Inscrire ou corriger des repas déjà servis",
             description: "Pour des services PASSÉS seulement, par lot : inscrire dans Cuisine ce qui a été servi sans y " \
                          "être noté, ou corriger un service passé (`prestation`), par exemple son prix ou la part due à " \
                          "qui l'a cuisiné. AUCUN email, et le total des séjours ne change pas (l'aperçu dit ceux dont " \
                          "le total devient un prix imposé). Un repas à venir se commande avec commander_prestations.",
             schema: {
               properties: {
                 prestations: {
                   type: "array", minItems: 1, maxItems: LIMITE,
                   items: {
                     type: "object", additionalProperties: false,
                     properties: {
                       prestation: PRESTATION.merge(description: "Pour corriger : le service passé (#13). Absent : on en inscrit un."),
                       type: { type: "string", enum: MealOrder::KINDS },
                       date: DATE, moment: MOMENT,
                       convives: { type: "integer", minimum: 1 },
                       prix_par_personne: { type: "number", description: "Ce que le client a payé par personne, en euros." },
                       sejour: { type: %w[integer string], description: "Le séjour (#1234), pour une inscription." },
                       pour_qui: { type: "string", description: "Sans séjour : le client, en clair." },
                       responsable: MEMBRE,
                       precisions: { type: "string" },
                       part_cuisine: { type: "number", description: "Ce qu'on doit à qui a cuisiné, en euros hors TVA ; absent : la règle des réglages ; 0 : rien." },
                       cuisine_reglee_le: { type: "string", format: "date", description: "Cette part a déjà été payée ce jour-là : elle n'ira sur aucun relevé." }
                     }
                   }
                 }
               },
               required: %w[prestations]
             }

        private

        def planifier(arguments)
          lot = Array(arguments["prestations"])
          raise Error, "Donne au moins une prestation." if lot.empty?
          raise Error, "#{LIMITE} prestations au plus par lot." if lot.size > LIMITE

          entrees = lot.map { |ligne| entree(ligne) }
          resume, etats = simuler do
            service = metier! { reprise(entrees) }
            [service.orders.map { |o| apercu_de(o) } + geles(service),
             entrees.map { |e| [e[:id] && MealOrder.find(e[:id]).attributes.except("updated_at"), e[:attributs]] }]
          end
          nouveaux = entrees.count { |e| e[:id].nil? }
          entete = "#{nouveaux} service(s) à inscrire, #{entrees.size - nouveaux} à corriger. Aucun email, aucun total de séjour ne change."
          Plan.new(resume: [entete, *resume].join("\n"), empreinte: etats, donnees: { entrees: entrees })
        end

        def appliquer(plan)
          service = metier! { reprise(plan.donnees[:entrees], whodunnit: whodunnit) }
          ["#{service.orders.size} service(s) enregistré(s) :", *service.orders.map { |o| apercu_de(o) }, *geles(service)].join("\n")
        end

        def reprise(entrees, whodunnit: nil)
          service = Kitchen::RecordPastMeals.new(
            whodunnit: whodunnit,
            entries: entrees.map { |e| Kitchen::RecordPastMeals::Entry.new(order: e[:id] && MealOrder.find(e[:id]), attributes: e[:attributs]) }
          )
          service.run!
          service
        end

        def metier!
          yield
        rescue Kitchen::RecordPastMeals::Refused => e
          raise Error, e.message
        rescue ActiveRecord::RecordInvalid => e
          raise Error, e.record.errors.full_messages.to_sentence
        end

        def entree(ligne)
          order = prestation!(ligne["prestation"]) if ligne["prestation"].present?
          attributs = communs(ligne)
          if order
            raise Error, "Un service déjà inscrit ne change pas de séjour ici." if ligne["sejour"].present?
          else
            raise Error, "Pour inscrire un service : type, date, convives et prix_par_personne." unless
              %i[kind date people unit_price_cents].all? { |cle| attributs.key?(cle) }

            attributs[:stay_id] = sejour_id!(ligne["sejour"]) if ligne["sejour"].present?
          end
          { id: order&.id, attributs: attributs }
        end

        def communs(ligne)
          attributs = {}
          attributs[:kind] = ligne["type"] if ligne["type"].present?
          attributs[:date] = date!(ligne["date"], "date") if ligne["date"].present?
          attributs[:moment] = moment!(ligne["moment"]) if ligne["moment"].present?
          attributs[:people] = convives!(ligne["convives"]) if ligne.key?("convives")
          attributs[:unit_price_cents] = cents!(ligne["prix_par_personne"]) if ligne.key?("prix_par_personne")
          attributs[:contact_label] = ligne["pour_qui"].strip if ligne["pour_qui"].present?
          attributs[:notes] = ligne["precisions"].strip if ligne["precisions"].present?
          attributs[:responsible_human_id] = membre!(ligne["responsable"]).id if ligne["responsable"].present?
          attributs[:cook_fee_cents] = cents!(ligne["part_cuisine"]) if ligne.key?("part_cuisine")
          attributs[:cook_settled_on] = date!(ligne["cuisine_reglee_le"], "cuisine_reglee_le") if ligne["cuisine_reglee_le"].present?
          attributs
        end

        def cents!(valeur)
          cents = prix_unitaire(valeur)
          raise Error, "Montant illisible « #{valeur} »." unless cents.is_a?(Integer)

          cents
        end

        def sejour_id!(reference)
          id = reference.to_s.delete("#").strip
          Stay.find_by(id: id)&.id || raise(Error, "Aucun séjour ##{id}.")
        end

        def apercu_de(order)
          part = "part cuisine #{euros(order.cook_fee_effective_cents)}"
          part += ", réglée le #{order.cook_settled_on}" if order.cook_settled_on
          "- #{ligne_prestation(order)} · #{part}#{" · #{order.notes}" if order.notes.present?}"
        end

        def geles(service)
          service.frozen_stays.map { |stay| "Séjour ##{stay.id} : son total de #{euros(stay.total_amount_cents)} devient un prix imposé, pour ne pas bouger." }
        end
      end
    end
  end
end
