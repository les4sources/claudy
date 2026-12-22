module Mcp
  module Tools
    module Activites
      # La file « Tenue à déclarer » : a eu lieu / n'a pas eu lieu. C'est ce qui
      # ouvre la rémunération du porteur au relevé trimestriel.
      class DeclarerTenue < Ecriture
        include Commun

        tool "declarer_tenue",
             title: "Déclarer la tenue d'activités",
             description: "Déclare qu'une ou plusieurs activités confirmées et passées ont eu lieu (held) ou non (no_show). " \
                          "« A eu lieu » ouvre la rémunération du porteur. Une fois déclarée, la tenue ne change plus. Aucun email. " \
                          "Une activité portée à plusieurs demande `tenue_par`.",
             schema: {
               properties: {
                 reservations: { type: "array", items: { type: %w[integer string] }, description: "Identifiants des réservations." },
                 tenue_par: TENUE_PAR,
                 tenue: { type: "string", enum: ExperienceBooking::OUTCOMES, description: "held (a eu lieu) ou no_show." }
               },
               required: %w[reservations tenue]
             }

        private

        def planifier(arguments)
          tenue = arguments["tenue"].to_s
          raise Error, "tenue : held ou no_show." unless ExperienceBooking::OUTCOMES.include?(tenue)

          liste = Array(arguments["reservations"]).map { |id| reservation!(id) }.uniq
          raise Error, "Donne au moins une réservation." if liste.empty?

          equipe! if liste.size > 1
          tenue_par = porteur!(arguments["tenue_par"])
          refus = liste.filter_map do |resa|
            next "##{resa.id} : déjà déclarée (#{resa.outcome_label})" if resa.outcome_recorded?
            next "##{resa.id} : pas confirmée" unless resa.confirmed?
            next "##{resa.id} : le créneau n'a pas encore eu lieu" if resa.slot_in_the_future?
            next unless resa.performer_missing?
            next "##{resa.id} : dis qui l'a tenue (tenue_par), elle est portée par #{resa.experience.carrier_names}" if tenue == "held" && tenue_par.nil?
            next "##{resa.id} : #{tenue_par.name} ne porte pas cette activité" if tenue_par && !resa.performer_among_carriers(tenue_par.id)
          end
          raise Error, "Impossible de déclarer : #{refus.join(' ; ')}." if refus.any?

          Plan.new(resume: "#{ExperienceBooking::OUTCOME_LABELS[tenue]} pour :\n#{liste.map { |r| "- #{ligne_reservation(r)}" }.join("\n")}" \
                           "#{"\nTenue par #{tenue_par.name}" if tenue_par && liste.any?(&:performer_missing?)}",
                   empreinte: [liste.map(&:id).sort, tenue, tenue_par&.id],
                   donnees: { ids: liste.map(&:id), tenue: tenue, tenue_par_id: tenue_par&.id })
        end

        def appliquer(plan)
          plan.donnees[:ids].each do |id|
            resa = reservation!(id)
            resa.record_outcome!(plan.donnees[:tenue], by: user.human,
                                                       performed_by: resa.performer_among_carriers(plan.donnees[:tenue_par_id]))
          end
          "#{plan.donnees[:ids].size} réservation(s) déclarée(s) : #{ExperienceBooking::OUTCOME_LABELS[plan.donnees[:tenue]]}."
        end
      end
    end
  end
end
