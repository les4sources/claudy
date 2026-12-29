module Mcp
  module Tools
    module Carte
      # Carte > Biodiversité (MapObservationsController#page).
      class Biodiversite < Base
        include Commun

        LIMITE = 200

        tool "biodiversite",
             title: "Relevés de biodiversité",
             description: "Les relevés de flore, faune et fonge (#id, espèce, date, observateur, effectif, point GPS), " \
                          "filtrés par règne, espèce, année, et le nombre d'espèces distinctes.",
             schema: {
               properties: {
                 regne: { type: "string", description: MapFeatureObservation::REALMS.map { |k, v| "#{k} (#{v})" }.join(", ") },
                 espece: { type: "string", description: "Nom commun exact (casse ignorée)." },
                 annee: { type: "integer" }
               }
             }

        def call(arguments)
          regne = choix!(arguments["regne"], MapFeatureObservation::REALMS, "règne")
          scope = MapFeature.filter_observations(realm: regne, species: arguments["espece"], year: arguments["annee"])
          total = scope.count
          releves = scope.limit(LIMITE).to_a
          observateurs = User.where(id: releves.filter_map(&:observer_id)).index_by(&:id)
          entete = "#{total} relevé(s), #{MapFeature.distinct_species_count(scope)} espèce(s) distincte(s)" \
                   "#{" — les #{LIMITE} plus récents" if total > LIMITE}"
          return "#{entete}." if releves.empty?

          lignes = releves.map do |r|
            qui = observateurs[r.observer_id]&.display_name || r.observer_name || "—"
            "Relevé ##{r.id} #{r.observed_on ? I18n.l(r.observed_on) : '?'} · #{r.realm_label} · #{r.species_common}" \
              "#{" (#{r.species_latin})" if r.species_latin}#{" ×#{r.observation_count}" if r.observation_count} · #{qui} · " \
              "#{point(r)}#{' · importé' if r.imported?}"
          end
          "#{entete} :\n#{lignes.join("\n")}"
        end
      end
    end
  end
end
