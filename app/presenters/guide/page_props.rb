# frozen_string_literal: true

module Guide
  # Un chapitre du Guide (`GuidePage`) lu seul, et son historique, pour les
  # écrans React. `chapters` : les sections publiées que ce compte lit ; `pages` :
  # les chapitres qu'il peut ouvrir, brouillons compris pour qui écrit.
  class PageProps
    # Une adresse avec un identifiant (`/…/12/edit`) mènerait à un seul dossier :
    # l'écran est alors seulement nommé.
    ONE_RECORD = %r{/\d+(?:/|\?|\z)}

    def initialize(page, view:, chapters:, pages:, writer:)
      @page = page
      @view = view
      @chapters = chapters
      @pages = pages
      @writer = writer
    end

    def show
      markdown = Markdown.render(page.body, new_page_links: writer, pages: pages)
      sections = chapters.ordered.includes(:pages).to_a
      # Un brouillon se feuillette seul : ses voisins ne sont pas dans le Guide.
      siblings = page.chapter.draft? ? page.chapter.pages.to_a : sections.flat_map(&:pages)
      index = siblings.index(page)
      {
        chapter: identity.merge(html: (markdown.to_html if page.body.present?), signature: signature,
                                contributors: page.contributors.map { |user| Signature.person(user) }, versions: page.revisions.size),
        menu: menu(sections, markdown.headings),
        previous: (link(siblings[index - 1]) if index&.positive?),
        following: (link(siblings[index + 1]) if index && siblings[index + 1]),
        backlinks: page.backlinks.select { |other| pages.exists?(other.id) }.map { |other| link(other).merge(section: other.chapter.title) },
        screens: page.screen_links.map { |screen| { name: screen.label.presence || screen.screen, url: screen_url(screen) } },
        can_write: writer,
        urls: urls.merge(edit: view.edit_guide_page_path(page), new_page: view.new_guide_page_path(chapter_id: page.chapter.id))
      }
    end

    def history
      revisions = page.revisions.includes(user: :human).to_a
      {
        chapter: identity,
        revisions: revisions.each_with_index.map { |revision, index| version(revision, number: revisions.size - index, current: index.zero?) },
        can_write: writer,
        urls: urls
      }
    end

    def revision(revision)
      {
        chapter: identity,
        revision: version(revision, number: revision.number, current: revision.id == page.revisions.first&.id)
          .merge(title: revision.title, html: Markdown.render(revision.body, pages: pages).to_html),
        can_write: writer,
        urls: urls
      }
    end

    private

    attr_reader :page, :view, :chapters, :pages, :writer

    def identity
      { id: page.id, title: page.title, section: { title: page.chapter.title, url: view.guide_chapter_path(page.chapter), draft: page.chapter.draft? } }
    end

    def urls = { root: view.guide_root_path, show: view.guide_page_path(page), history: view.guide_page_revisions_path(page), drafts: view.drafts_guide_chapters_path }

    def signature
      return if page.last_editor.nil? || page.last_edited_at.nil?

      { by: Signature.person(page.last_editor), at: Signature.moment(page.last_edited_at), via_claude: page.revisions.first&.via_claude? || false }
    end

    def version(revision, number:, current:)
      {
        id: revision.id,
        number: number,
        current: current,
        url: view.guide_page_revision_path(page, revision),
        restore_url: view.restore_guide_page_revision_path(page, revision),
        by: Signature.person(revision.user),
        at: Signature.moment(revision.created_at),
        via_claude: revision.via_claude?,
        summary: revision.summary.presence,
        # Le titre d'alors, quand il a changé depuis.
        old_title: (revision.title if revision.title != page.title)
      }
    end

    def menu(sections, headings)
      {
        chapters: page.chapter.pages.each_with_index.map { |other, index| link(other).merge(number: index + 1, empty: other.body.blank?) },
        headings: headings.map(&:to_h),
        other_sections: (sections - [page.chapter]).map { |chapter| { title: chapter.title, url: view.guide_chapter_path(chapter) } }
      }
    end

    def link(other) = { id: other.id, title: other.title, url: view.guide_page_path(other) }

    def screen_url(screen) = (screen.path if screen.path.present? && !screen.path.match?(ONE_RECORD))
  end
end
