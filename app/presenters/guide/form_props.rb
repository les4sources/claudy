# frozen_string_literal: true

module Guide
  # Les formulaires du Guide : une section (`GuideChapter`), un chapitre
  # (`GuidePage`).
  class FormProps
    def initialize(view:)
      @view = view
    end

    def section(chapter)
      saved = chapter.persisted?
      {
        section: { title: chapter.title.to_s, description: chapter.description.to_s, access_roles: chapter.access_roles },
        roles: GuideChapter::READER_ROLES.map { |role| { value: role, label: Access.label(role) } },
        persisted: saved,
        removable: saved && chapter.removable?,
        urls: { root: view.guide_root_path, back: saved ? view.guide_chapter_path(chapter) : view.guide_root_path,
                submit: saved ? view.guide_chapter_path(chapter) : view.guide_chapters_path }
      }
    end

    def page(page)
      saved = page.persisted?
      {
        chapter: { title: page.title.to_s, guide_chapter_id: page.guide_chapter_id.to_s, body: page.body.to_s },
        sections: GuideChapter.ordered.map { |chapter| { value: chapter.id.to_s, label: chapter.draft? ? "#{chapter.title} (brouillon)" : chapter.title } },
        # Ce qu'on peut lier d'un `[[`, dans l'ordre du sommaire.
        linkable: GuidePage.joins(:chapter).merge(GuideChapter.ordered).order(:position, :id).includes(:chapter)
                           .where.not(id: page.id).map { |other| { title: other.title, section: other.chapter.title } },
        persisted: saved,
        urls: { root: view.guide_root_path, section: view.guide_chapter_path(page.chapter),
                back: saved ? view.guide_page_path(page) : view.guide_chapter_path(page.chapter),
                submit: saved ? view.guide_page_path(page) : view.guide_pages_path, upload: view.rails_direct_uploads_path }
      }
    end

    private

    attr_reader :view
  end
end
