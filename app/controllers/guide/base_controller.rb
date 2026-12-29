module Guide
  # Le Guide des 4 Sources (Michael, 2026-10-19). Tous les rôles le lisent
  # (`access_section :guide`, en lecture pour tous sauf les Sourciers) ; seuls
  # ceux qui l'ont en écriture ouvrent ses formulaires — y compris en GET, sinon
  # un rôle en lecture verrait un formulaire qu'il ne pourrait pas soumettre.
  class BaseController < ::InertiaController
    access_section :guide

    private

    # Jamais un compte restreint à ses activités, même Sourcier sur le papier.
    def guide_writer? = current_user&.guide_writer? || false

    # Les chapitres et les pages que ce compte lit (Michael, 2026-10-19 : chaque
    # chapitre choisit ses rôles, les Sourciers lisent tout). Le Guide publié :
    # ni les listes ni la recherche ne montrent un brouillon.
    def readable_chapters = GuideChapter.readable_by(current_user)

    def readable_pages = GuidePage.readable_by(current_user)

    # Ce qu'il ouvre par son adresse : les brouillons aussi, pour qui écrit.
    def openable_chapters = GuideChapter.openable_by(current_user)

    def openable_pages = GuidePage.openable_by(current_user)

    # La page demandée. Dans un chapitre fermé à ce compte : retour au sommaire.
    def set_readable_page(id)
      @page = openable_pages.find_by(id: id.to_i)
      return if @page
      raise ActiveRecord::RecordNotFound unless GuidePage.exists?(id.to_i)

      redirect_to guide_root_path, alert: "Ce chapitre n'est pas ouvert à ton rôle."
    end

    def page_props = Guide::PageProps.new(@page, view: helpers, chapters: readable_chapters, pages: openable_pages, writer: guide_writer?)

    def require_guide_writer!
      return if guide_writer?

      redirect_to guide_root_path, alert: "Seuls les Sourciers modifient le Guide."
    end

    # Un refus revient sur le formulaire, chaque raison sous son champ.
    def refuse_form(record, path)
      redirect_to path, inertia: { errors: record.errors.to_hash.transform_values(&:first) }
    end
  end
end
