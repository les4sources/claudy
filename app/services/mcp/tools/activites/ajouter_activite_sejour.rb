module Mcp
  module Tools
    module Activites
      # « Ajouter une activité » sur la fiche séjour (ExperienceBookingsController#create).
      class AjouterActiviteSejour < Ecriture
        include Commun
        include Sejours::Commun

        tool "ajouter_activite_sejour",
             title: "Ajouter une activité à un séjour",
             description: "Ajoute une activité à un séjour : `activite`, `date` et `heure` convenus avec le porteur, sans qu'un " \
                          "créneau soit ouvert ; ou un `creneau` existant (voir disponibilites). « pending » " \
                          "(défaut) reste à confirmer ; « confirmed » l'inscrit d'office et ENVOIE UN EMAIL " \
                          "AU CLIENT. L'équipe peut dépasser la capacité du créneau ; l'aperçu le signale. `tenue_par` : " \
                          "la personne qui tient la prestation quand ce n'est pas le porteur de l'activité ; " \
                          "`remuneration` : ce qu'on lui doit, quand ce n'est pas le tarif horaire × la durée.",
             schema: {
               properties: {
                 sejour: Sejours::Commun::SEJOUR, activite: ACTIVITE, date: DATE,
                 heure: { type: "string", description: "Heure de début, « 10h » ou « 10:30 »." }, creneau: CRENEAU,
                 participants: { type: "integer" },
                 statut: { type: "string", enum: ExperienceBooking::ADMIN_CREATABLE_STATUSES, description: "pending (défaut) ou confirmed." },
                 tenue_par: TENUE_PAR, remuneration: REMUNERATION
               },
               required: %w[sejour participants]
             }

        def self.transactionnel? = false

        private

        def planifier(arguments)
          equipe!
          stay = sejour!(arguments["sejour"])
          participants = arguments["participants"].to_i
          raise Error, "Donne un nombre de participants." unless participants.positive?

          ou = place(arguments)
          creneau = creneau!(ou[:creneau_id]) if ou[:creneau_id]
          activite = creneau&.experience || activite!(ou[:activite_id])

          statut_cible = ExperienceBooking::ADMIN_CREATABLE_STATUSES.include?(arguments["statut"]) ? arguments["statut"] : "pending"
          tenue_par = tenue_par!(arguments["tenue_par"], activite)
          remuneration = remuneration_cents!(arguments["remuneration"])
          places = creneau&.available_spots
          apres = simuler do
            inscrire(Stay.find(stay.id), creneau_de(ou, participants), participants, statut_cible, tenue_par&.id, remuneration)
            Stay.find(stay.id).total_amount_cents
          end
          email = email_client_activite(ExperienceBooking.new(stay: stay))
          avis = if statut_cible == "pending" then "Elle reste à confirmer ; aucun email pour l'instant."
                 elsif email then "Un email part au client (#{email})."
                 else "Aucun email ne pourra partir (client sans adresse)."
                 end
          depassement = places && participants > places ? "\n⚠ Dépasse la capacité : #{places} place(s) libre(s) seulement." : ""
          Plan.new(
            resume: "#{ligne_sejour(stay)}\n+ #{creneau ? ligne_creneau(creneau) : "#{activite.name} le #{ou[:date]} à #{ou[:heure]}"}\n#{participants} participant(s), " \
                    "#{ExperienceBooking::STATUS_LABELS[statut_cible]}#{depassement}\n" \
                    "#{ligne_tenue(activite, tenue_par, remuneration)}" \
                    "Total du séjour : #{euros(stay.total_amount_cents)} → #{euros(apres)}\n#{avis}",
            empreinte: [etat(stay), ou, creneau&.booked_participants, participants, statut_cible, tenue_par&.id, remuneration],
            donnees: { stay_id: stay.id, ou: ou, participants: participants, statut: statut_cible,
                       tenue_par_id: tenue_par&.id, remuneration_cents: remuneration }
          )
        end

        def appliquer(plan)
          d = plan.donnees
          stay = Stay.find(d[:stay_id])
          resa = inscrire(stay, creneau_de(d[:ou], d[:participants]), d[:participants], d[:statut], d[:tenue_par_id], d[:remuneration_cents])
          ActivitySelectionMailer.booking_added_by_team(resa).deliver_later if resa.confirmed?
          "Activité ajoutée : #{ligne_reservation(resa)}. Total du séjour : #{euros(stay.reload.total_amount_cents)}."
        end

        def place(arguments)
          return { creneau_id: creneau!(arguments["creneau"]).id } if arguments["creneau"].present?

          { activite_id: activite!(arguments["activite"]).id, date: date!(arguments["date"], "date").iso8601, heure: arguments["heure"].to_s.strip }
        end

        def creneau_de(place, participants)
          return creneau!(place[:creneau_id]) if place[:creneau_id]

          ::Activities::GroupSlot.find_or_create!(experience: activite!(place[:activite_id]), date: place[:date],
                                                  starts_at: place[:heure], participants: participants)
        rescue ServiceError => e
          raise Error, e.message
        end

        def inscrire(stay, creneau, participants, statut, tenue_par_id = nil, remuneration_cents = nil)
          resa = stay.experience_bookings.new(experience_availability: creneau, participants: participants, status: statut,
                                              performed_by_id: tenue_par_id, carrier_fee_cents: remuneration_cents)
          resa.capacity_override = true
          resa.save!
          recalculer!(stay)
          resa
        end
      end
    end
  end
end
