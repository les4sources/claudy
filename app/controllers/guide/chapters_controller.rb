module Guide
  class ChaptersController < BaseController
    before_action :require_guide_writer!, except: :show
    before_action :set_chapter, only: %i[edit update destroy reorder_pages publish unpublish]

    # Une section du Guide (Michael, 2026-11-12) : tous ses chapitres à lire
    # d'affilée, ses tableaux, et à droite un menu pour sauter de l'un à l'autre
    # ou revenir à toutes les sections.
    def show
      chapter = openable_chapters.find_by(id: params[:id].to_i)
      if chapter.nil?
        raise ActiveRecord::RecordNotFound unless GuideChapter.exists?(params[:id].to_i)

        return redirect_to(guide_root_path, alert: "Cette section n'est pas ouverte à ton rôle.")
      end

      render inertia: Guide::SectionProps.new(chapter, user: current_user, writer: guide_writer?).call
    end

    # Les sections en brouillon (Michael, 2026-12-29), hors du Guide publié.
    def drafts
      render inertia: Guide::HomeProps.new(view: helpers, chapters: GuideChapter.drafts, pages: openable_pages, writer: true).drafts
    end

    def unpublish
      @chapter.update!(draft: true)
      redirect_to drafts_guide_chapters_path, status: :see_other,
                                              notice: "La section « #{@chapter.title} » est en brouillon : elle n'est plus dans le Guide."
    end

    def publish
      @chapter.update!(draft: false)
      redirect_to guide_chapter_path(@chapter), status: :see_other, notice: "La section « #{@chapter.title} » est publiée dans le Guide."
    end

    def new
      render inertia: form_props(GuideChapter.new)
    end

    def create
      chapter = GuideChapter.new(chapter_params)
      if chapter.save
        redirect_to guide_chapter_path(chapter), notice: "La section est créée."
      else
        refuse_form(chapter, new_guide_chapter_path)
      end
    end

    def edit
      render inertia: form_props(@chapter)
    end

    def update
      if @chapter.update(chapter_params)
        redirect_to guide_chapter_path(@chapter), notice: "La section est enregistrée."
      else
        refuse_form(@chapter, edit_guide_chapter_path(@chapter.id))
      end
    end

    def destroy
      unless @chapter.removable?
        return redirect_to(edit_guide_chapter_path(@chapter), status: :see_other,
                           alert: "Cette section a encore des chapitres ou des tableaux : déplace-les ou retire-les d'abord.")
      end

      @chapter.soft_delete!(validate: false)
      redirect_to @chapter.draft? ? drafts_guide_chapters_path : guide_root_path,
                  status: :see_other, notice: "La section « #{@chapter.title} » est retirée du Guide."
    end

    # Glisser-déposer des sections, à l'accueil du Guide.
    def reorder
      GuideChapter.reorder!(params[:ids])
      redirect_to guide_root_path, status: :see_other
    end

    # Glisser-déposer des chapitres d'une section, dans son menu.
    def reorder_pages
      GuidePage.reorder!(@chapter, params[:ids])
      redirect_to guide_chapter_path(@chapter), status: :see_other
    end

    private

    def form_props(chapter) = Guide::FormProps.new(view: helpers).section(chapter)

    def set_chapter
      @chapter = GuideChapter.find(params[:id].to_i)
    end

    def chapter_params
      params.require(:guide_chapter).permit(:title, :description, access_roles: [])
    end
  end
end
