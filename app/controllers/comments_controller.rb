# Les commentaires polymorphes (epic #242, phase 1). Trois actions, une seule
# réponse : le fil complet, remplacé en Turbo Stream. La page appelante n'a rien
# à savoir de plus que « rends le composant ».
#
# Le type de l'objet commenté vient du formulaire. Il est résolu par la LISTE
# BLANCHE `Comment::COMMENTABLE_TYPES`, jamais par un `constantize` libre : un
# paramètre forgé ne doit pas pouvoir instancier une classe au hasard.
class CommentsController < BaseController
  # Un fil appartient à la section de ce qu'il commente (`COMMENTABLE_SECTIONS`) :
  # on y écrit si on peut écrire dans cette section, pas au-delà.
  access_section :everyone
  COMMENTABLE_SECTIONS = {
    "Event" => :events,
    "ExperienceBooking" => :events,
    "ExpenseReport" => :accounting,
    "PurchaseInvoice" => :accounting,
    "CashEntry" => :accounting
  }.freeze

  before_action :get_comment, only: %i[update destroy]
  before_action :authorize_author!, only: %i[update destroy]
  before_action :authorize_commentable_section!

  def create
    @commentable = resolve_commentable
    return head :not_found if @commentable.nil?

    @comment = @commentable.comments.build(body: body_param, author: current_user)

    if @comment.save
      # Les destinataires sont prévenus par le service dédié — le contrôleur ne
      # crée jamais de `Notification` lui-même (epic #242, décision 2).
      Notifications::CommentPosted.call(@comment)
      # « Demander une info » (phase 3) : en plus du fil, on interpelle
      # NOMMÉMENT le bénéficiaire. `CommentPosted` le prévient déjà, mais sous
      # un titre qui dit « quelqu'un a commenté » — pas « on attend quelque
      # chose de toi ».
      # Réservé à qui traite la note : le bénéficiaire qui répond ne s'interpelle pas lui-même.
      Notifications::InfoRequested.call(@comment) if params[:info_request] == "1" && section_writable?(:accounting)
      render_thread
    else
      render_thread(draft: @comment, status: :unprocessable_entity)
    end
  end

  def update
    @commentable = @comment.commentable

    if @comment.update(body: body_param)
      render_thread
    else
      render_thread(status: :unprocessable_entity)
    end
  end

  def destroy
    @commentable = @comment.commentable
    @comment.soft_delete!(validate: false)
    render_thread
  end

  private

  def get_comment
    @comment = Comment.find(params[:id])
  end

  def authorize_commentable_section!
    type = @comment&.commentable_type || params.dig(:comment, :commentable_type).to_s
    return if section_writable?(COMMENTABLE_SECTIONS.fetch(type, :full))
    return if own_expense_report?(type)

    head :forbidden
  end

  # Le bénéficiaire d'une note de frais répond à la compta depuis « Mes notes
  # de frais » (Michael 2026-12-09) : la question lui est posée, il doit
  # pouvoir y répondre sans ouvrir la Comptabilité. Sa note, et elle seule.
  def own_expense_report?(type)
    return false unless type == "ExpenseReport" && current_user&.human_id.present?

    report_id = @comment&.commentable_id || params.dig(:comment, :commentable_id)
    ExpenseReport.for_human(current_user.human_id).exists?(id: report_id)
  end

  # Un utilisateur ne touche qu'à ses commentaires ; un admin global peut
  # intervenir sur tout le fil (`Comment#editable_by?`).
  def authorize_author!
    return if @comment.editable_by?(current_user)

    head :forbidden
  end

  # Le type demandé DOIT figurer dans la liste blanche, sinon 404 : ni message
  # d'erreur bavard, ni classe instanciée. Un objet introuvable donne le même
  # 404 — un type valide ne doit pas se distinguer d'un type refusé.
  def resolve_commentable
    type = params.dig(:comment, :commentable_type).to_s
    return nil unless Comment::COMMENTABLE_TYPES.include?(type)

    type.constantize.find_by(id: params.dig(:comment, :commentable_id))
  end

  def body_param = params.require(:comment).permit(:body)[:body]

  # Une seule sortie : le fil entier, remplacé sur place. En Turbo Stream quand
  # le navigateur le demande, sinon un retour à la page de l'objet — le fil
  # reste utilisable sans JavaScript.
  def render_thread(draft: nil, status: :ok)
    respond_to do |format|
      format.turbo_stream do
        thread = render_to_string(
          Comments::ThreadComponent.new(commentable: @commentable,
                                        current_user: current_user,
                                        comment: draft),
          layout: false
        )
        render turbo_stream: turbo_stream.replace(Comment.thread_dom_id(@commentable), thread),
               status: status
      end
      # Un écran React (Inertia) ou un navigateur sans JavaScript : retour à la
      # page, avec la raison si le commentaire n'a pas été gardé.
      format.html do
        problem = (draft || @comment).errors.full_messages.to_sentence.presence
        redirect_back fallback_location: root_path, alert: problem
      end
    end
  end

  def set_presenters
    @menu_presenter = Components::MenuPresenter.new
  end
end
