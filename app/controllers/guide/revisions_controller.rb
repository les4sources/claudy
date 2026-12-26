module Guide
  # L'historique d'une page : toutes ses versions, chacune lisible telle
  # qu'elle était, et le retour à l'une d'elles (qui ajoute une version).
  class RevisionsController < BaseController
    before_action :require_guide_writer!, only: :restore
    before_action -> { set_readable_page(params[:page_id]) }

    def index
      render inertia: page_props.history
    end

    def show
      render inertia: page_props.revision(@page.revisions.find(params[:id]))
    end

    def restore
      revision = @page.revisions.find(params[:id])
      Guide::SavePage.new(@page, user: current_user).restore(revision)
      redirect_to guide_page_path(@page), notice: "Le chapitre est revenu à la version #{revision.number}."
    end
  end
end
