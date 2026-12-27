# Les fils de commentaires de la carte (epic #348, phase 11).
#
# Création ATOMIQUE : en mode Commentaires, toucher la carte ouvre la fiche
# d'un point qui n'existe pas encore (`new`, lat/lng dans l'URL). Le point et
# son premier message ne sont créés qu'ensemble, à la publication (`create`) :
# annuler ou fermer la fiche ne laisse aucun point orphelin, puisqu'il n'y a
# rien à supprimer.
#
# Chaque geste rend le fil à jour (`MapSheetResponse`) et dit à la carte quoi
# refaire : recharger la bulle du point, ou l'effacer quand la racine part.
#
# On ne supprime que SES messages (403 sinon). Un message inconnu ou déjà
# supprimé n'existe pas (404).
class MapCommentsController < InertiaController
  include MapSheetResponse

  access_section :map

  before_action :get_comment, only: %i[reply resolve reopen destroy]

  # GET /map/comments/new?lat=…&lng=… — la fiche d'un point pas encore créé.
  def new
    return if left_for_map?

    lat, lng = coordinates
    render_map_data({ sheet: { kind: "commentNew", title: "Nouveau commentaire", can_edit: helpers.map_editable?,
                               url: map_comments_path, point: { lat: lat, lng: lng } } })
  end

  # POST /map/comments — lat, lng, map_comment[body].
  def create
    lat, lng = coordinates
    feature = MapLayer.for_kind(:comments).map_features.new(
      feature_kind: "comment", created_by: current_user,
      geometry: { "type" => "Point", "coordinates" => [lng, lat] }
    )
    comment = feature.map_comments.build(author: current_user, body: body_param)

    # `has_many` enregistre le message neuf avec le point, dans la même
    # transaction : l'un ne peut pas exister sans l'autre.
    if comment.valid? && feature.save
      respond_thread(feature, status: :created)
    else
      refuse_sheet(comment.errors[:body].any? ? "Écris un premier message." : "Ce point n'a pas pu être posé sur la carte.")
    end
  end

  def reply
    reply = @comment.reply!(author: current_user, body: body_param)
    render_sheet(reply.map_feature.reload, event: { type: "comments" })
  rescue ActiveRecord::RecordInvalid
    refuse_sheet("Écris un message.")
  end

  def resolve
    @comment.resolve!(by: current_user)
    respond_thread(@comment.map_feature)
  end

  def reopen
    @comment.reopen!
    respond_thread(@comment.map_feature)
  end

  def destroy
    return head :forbidden unless @comment.removable_by?(current_user)

    feature = @comment.map_feature
    @comment.remove!
    if @comment.root?
      render_sheet(nil, event: deleted_event(feature))
    else
      render_sheet(feature.reload, event: { type: "comments" })
    end
  end

  private

  def get_comment
    @comment = MapComment.find(params[:id])
  end

  def body_param
    params.dig(:map_comment, :body)
  end

  # Illisible = nil : la validation GeoJSON du point le refuse.
  def coordinates
    [Float(params[:lat], exception: false), Float(params[:lng], exception: false)]
  end

  def respond_thread(feature, status: :ok)
    render_sheet(feature.reload, event: saved_event(feature), status: status)
  end
end
