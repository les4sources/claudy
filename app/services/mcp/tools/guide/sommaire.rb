module Mcp
  module Tools
    module Guide
      # Le sommaire du Guide et sa recherche (Guide::PagesController#index).
      class Sommaire < Base
        include Commun

        tool "guide",
             title: "Le Guide des 4 Sources (sommaire)",
             description: "Le manuel interne du collectif : procédures (ex. « Soumettre une note de frais »), " \
                          "arrivée et départ des membres, coordonnées administratives… Sans argument : le sommaire, " \
                          "chapitres et pages avec leurs identifiants. Avec `recherche` : les pages qui contiennent " \
                          "tous ces mots (titre ou texte). Les chapitres en brouillon sont listés à part, pour " \
                          "les Sourciers seulement ; la recherche ne les lit pas. Pour lire une page : page_guide.",
             schema: { properties: { recherche: { type: "string", description: "Mots à chercher dans les pages." } } }

        def call(arguments)
          return recherche(arguments["recherche"].to_s.strip) if arguments["recherche"].present?

          chapitres = chapitres_lisibles.ordered.includes(pages: { last_editor: :human }).to_a
          brouillons = user.guide_writer? ? GuideChapter.drafts.ordered.includes(pages: { last_editor: :human }).to_a : []
          return "Le Guide est vide : aucun chapitre pour l'instant." if chapitres.empty? && brouillons.empty?

          texte = "Le Guide des 4 Sources — #{chapitres.size} chapitre(s) :\n\n#{lignes(chapitres)}"
          texte += "\n\nEn brouillon, hors du Guide publié — #{brouillons.size} chapitre(s) :\n\n#{lignes(brouillons)}" if brouillons.any?
          texte
        end

        private

        def lignes(chapitres)
          chapitres.map do |chapitre|
            entete = "Chapitre ##{chapitre.id} « #{chapitre.title} »#{" — #{chapitre.description}" if chapitre.description.present?}"
            entete += "\n  Lu par : #{['Sourciers', *chapitre.reader_labels].join(', ')}" if user.guide_writer?
            pages = chapitre.pages.map { |page| "  - #{ligne_page(page)}" }
            [entete, *(pages.presence || ["  (aucune page)"])].join("\n")
          end.join("\n\n")
        end

        def recherche(texte)
          pages = pages_lisibles.search(texte).includes(:chapter, last_editor: :human).order(:title).limit(30).to_a
          return "Aucune page du Guide ne contient « #{texte} »." if pages.empty?

          lignes = pages.map { |page| "- #{ligne_page(page)} (chapitre « #{page.chapter.title} »)\n  #{page.excerpt(220)}" }
          "#{pages.size} page(s) pour « #{texte} » :\n#{lignes.join("\n")}"
        end
      end
    end
  end
end
