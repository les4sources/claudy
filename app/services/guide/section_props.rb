module Guide
  # La page d'une section du Guide, en React (Michael 2026-12-17) : ses
  # chapitres lus d'affilée (HTML rendu par `Guide::Markdown`, sans HTML brut),
  # ses tableaux, le menu de droite, et ce que la grille demande pour ses
  # cellules (personnes de Claudy, chapitres du Guide qu'on peut citer).
  class SectionProps
    include Rails.application.routes.url_helpers

    def initialize(chapter, user:, writer:)
      @chapter = chapter
      @user = user
      @writer = writer
    end

    def self.page_link(page)
      { id: page.id, title: page.title, section: page.chapter&.title, url: Rails.application.routes.url_helpers.guide_page_path(page),
        empty: page.body.blank? }
    end

    def call
      openable = GuidePage.openable_by(@user)
      tables = @chapter.tables.ordered.includes(:last_editor, :created_by).to_a
      {
        section: {
          id: @chapter.id,
          title: @chapter.title,
          description: @chapter.description.to_s,
          draft: @chapter.draft?,
          readers: (@chapter.readers_sentence if @writer)
        },
        chapters: @chapter.pages.includes(last_editor: :human).each_with_index.map do |page, index|
          chapter_props(page, index, openable)
        end,
        other_sections: GuideChapter.readable_by(@user).ordered.where.not(id: @chapter.id)
                                    .map { |other| { title: other.title, url: guide_chapter_path(other) } },
        tables: tables.map { |table| Guide::Tables::Payload.new(table).call },
        people: people(tables),
        guide_pages: openable.includes(:chapter).joins(:chapter).order("guide_chapters.position", :position, :id)
                             .map { |page| self.class.page_link(page) },
        can_write: @writer,
        urls: {
          root: guide_root_path,
          drafts: drafts_guide_chapters_path,
          publish: publish_guide_chapter_path(@chapter),
          unpublish: unpublish_guide_chapter_path(@chapter),
          edit_section: edit_guide_chapter_path(@chapter),
          new_page: new_guide_page_path(chapter_id: @chapter.id),
          reorder_pages: reorder_pages_guide_chapter_path(@chapter),
          create_table: guide_chapter_tables_path(@chapter),
          preview: preview_guide_tables_path
        }
      }
    end

    private

    def chapter_props(page, index, openable)
      editor = page.last_editor
      {
        id: page.id,
        number: index + 1,
        title: page.title,
        url: guide_page_path(page),
        edit_url: edit_guide_page_path(page),
        history_url: guide_page_revisions_path(page),
        html: (Guide::Markdown.render(page.body, new_page_links: @writer, pages: openable).to_html if page.body.present?),
        editor: Guide::Tables::Payload.user(editor),
        edited_on: (I18n.l(page.last_edited_at.to_date, format: "%-d %b %Y") if editor && page.last_edited_at)
      }
    end

    # Les personnes qu'on choisit dans une colonne « Personne », et celles
    # déjà citées même si elles ne sont plus actives.
    def people(tables)
      cited = tables.flat_map { |table| table.rows.flat_map { |row| row.values.values.grep(Array).flatten } }.grep(Integer)
      humans = Human.all.to_a
      humans += Human.including_inactive.where(id: cited - humans.map(&:id)).to_a if cited.any?
      humans.map { |human| Guide::Tables::Payload.human(human).merge(active: human.status == "active") }
    end
  end
end
