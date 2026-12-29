module Guide
  class PagesController < BaseController
    before_action :require_guide_writer!, except: %i[index show]
    before_action -> { set_readable_page(params[:id]) }, only: %i[show edit update destroy]

    def index
      home = Guide::HomeProps.new(view: helpers, chapters: readable_chapters, pages: readable_pages, writer: guide_writer?)
      render inertia: home.call(params[:q].to_s.strip)
    end

    def show
      render inertia: page_props.show
    end

    def new
      chapter = GuideChapter.find_by(id: params[:chapter_id]) || GuideChapter.order(:draft).ordered.first
      return redirect_to(new_guide_chapter_path, alert: "Crée d'abord une section.") if chapter.nil?

      # `title` : depuis un lien `[[Titre]]` vers une page qui n'existe pas encore.
      page = GuidePage.new(chapter: chapter, title: params[:title].to_s.squish.first(160).presence)
      render inertia: form_props(page)
    end

    def create
      page = GuidePage.new
      if Guide::SavePage.new(page, user: current_user).call(page_params)
        redirect_to guide_page_path(page), notice: created_notice(page)
      else
        refuse_form(page, new_guide_page_path(chapter_id: page.guide_chapter_id))
      end
    end

    def edit
      render inertia: form_props(@page)
    end

    def update
      if Guide::SavePage.new(@page, user: current_user).call(page_params)
        redirect_to guide_page_path(@page), notice: "Le chapitre est enregistré."
      else
        refuse_form(@page, edit_guide_page_path(@page.id))
      end
    end

    def destroy
      @page.soft_delete!(validate: false)
      redirect_to guide_chapter_path(@page.chapter), status: :see_other, notice: "Le chapitre « #{@page.title} » est retiré du Guide."
    end

    private

    def created_notice(page)
      page.chapter.draft? ? "Le chapitre est enregistré dans une section en brouillon." : "Le chapitre est publié dans le Guide."
    end

    def form_props(page) = Guide::FormProps.new(view: helpers).page(page)

    def page_params
      params.require(:guide_page).permit(:title, :body, :guide_chapter_id, :summary)
    end
  end
end
