# frozen_string_literal: true

module Guide
  # L'accueil du Guide (`guide/pages/index`) : une carte par section, ce qui a
  # bougé récemment, et la recherche. `chapters` / `pages` : ce que ce compte lit.
  class HomeProps
    # Les premiers chapitres d'une section, cités sur sa carte.
    SHOWN_CHAPTERS = 4
    RECENT = 5

    def initialize(view:, chapters:, pages:, writer:)
      @view = view
      @chapters = chapters
      @pages = pages
      @writer = writer
    end

    def call(query)
      {
        query: query,
        results: (results(query) if query.present?),
        sections: listed_sections.map { |chapter| section(chapter) },
        recent: recent,
        # « Vide » et « rien d'ouvert à ton rôle » ne se disent pas pareil.
        closed: chapters.none? && GuideChapter.published.exists?,
        can_write: writer,
        # Le chemin vers les brouillons, pour qui écrit et quand il y en a.
        drafts: (writer ? GuideChapter.drafts.count : 0),
        urls: { root: view.guide_root_path, new_section: view.new_guide_chapter_path, new_page: view.new_guide_page_path,
                reorder: view.reorder_guide_chapters_path, drafts: view.drafts_guide_chapters_path }
      }
    end

    # La page « Brouillons » (`guide/chapters/drafts`) : `chapters` = les
    # sections en brouillon.
    def drafts
      {
        sections: listed_sections.map { |chapter| section(chapter).merge(publish_url: view.publish_guide_chapter_path(chapter)) },
        urls: { root: view.guide_root_path }
      }
    end

    private

    attr_reader :view, :chapters, :pages, :writer

    def results(query)
      pages.search(query).includes(:chapter).order(:title).map do |page|
        { id: page.id, title: page.title, section: page.chapter.title, excerpt: page.excerpt, url: view.guide_page_path(page) }
      end
    end

    def listed_sections = chapters.ordered.includes(pages: { last_editor: :human })

    def section(chapter)
      listed = chapter.pages.to_a
      last = listed.select { |page| page.last_edited_at && page.last_editor }.max_by(&:last_edited_at)
      {
        id: chapter.id,
        title: chapter.title,
        url: view.guide_chapter_path(chapter),
        description: chapter.description.presence,
        chapters: listed.first(SHOWN_CHAPTERS).map(&:title),
        count: listed.size,
        edited: (last && { by: Signature.person(last.last_editor), on: view.ui_short_date(last.last_edited_at.to_date) }),
        readers: (chapter.readers_sentence if writer)
      }
    end

    def recent
      pages.where.not(last_edited_at: nil).includes(:chapter, last_editor: :human).order(last_edited_at: :desc).limit(RECENT).map do |page|
        { id: page.id, title: page.title, section: page.chapter.title, url: view.guide_page_path(page),
          by: Signature.person(page.last_editor), ago: "il y a #{view.time_ago_in_words(page.last_edited_at)}" }
      end
    end
  end
end
