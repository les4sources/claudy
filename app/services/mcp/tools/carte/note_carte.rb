module Mcp
  module Tools
    module Carte
      # Les notes datées d'un objet de la carte : « 12 mars : bourgeons gelés ».
      class NoteCarte < Ecriture
        include Commun

        tool "note_carte",
             title: "Note datée sur la carte",
             description: "`ajouter` une note datée (« bourgeons gelés ») à un `element` de la carte, " \
                          "ou `supprimer` une `note` (#id, rendu par les fiches ; motif obligatoire).",
             schema: {
               properties: {
                 geste: { type: "string", enum: %w[ajouter supprimer] },
                 element: ELEMENT,
                 note: { type: %w[integer string], description: "La note (#id), pour supprimer." },
                 texte: TEXTE,
                 date: DATE.merge(description: "Date de la note (défaut : aujourd'hui).")
               },
               required: %w[geste]
             }

        private

        def planifier(arguments)
          if arguments["geste"] == "supprimer"
            note = MapNote.with_live_subject.includes(:author).find_by(id: id!(arguments["note"], "note")) ||
                   raise(Error, "Aucune note ##{arguments['note'].to_s.delete('#')}.")
            motif!({ "motif" => @motif })
            return Plan.new(resume: "SUPPRIMER #{ligne_note(note)}", empreinte: [etat_de(note)], donnees: { id: note.id })
          end
          raise Error, "geste : ajouter ou supprimer." unless arguments["geste"] == "ajouter"

          sujet = element!(arguments["element"])
          date = date_ou_nil(arguments["date"], "date") || Date.current

          note = valide!(sujet.map_notes.new(author: user, body: arguments["texte"], noted_on: date))
          Plan.new(resume: "Noter sur l'objet ##{sujet.id} #{sujet.display_name}, le #{I18n.l(date)} : « #{note.body} »",
                   empreinte: [sujet.id, note.body, date.iso8601],
                   donnees: { element: sujet.id, texte: note.body, date: date.iso8601 })
        end

        def appliquer(plan)
          d = plan.donnees
          if d[:element].nil?
            note = MapNote.find(d[:id])
            note.soft_delete!(validate: false)
            return "Note ##{note.id} supprimée."
          end

          note = MapFeature.find(d[:element]).map_notes.create!(author: user, body: d[:texte], noted_on: Date.iso8601(d[:date]))
          "#{ligne_note(note)} ajoutée."
        end
      end
    end
  end
end
