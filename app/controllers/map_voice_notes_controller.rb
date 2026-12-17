# Les notes vocales d'un nœud de réseau (Michael, 2026-12-17) : sur le
# terrain, devant la vanne, on parle plus vite qu'on n'écrit. Une note vocale
# est une `MapNote` qui porte un enregistrement (`audio`) ; le texte reste
# facultatif.
#
# Le porteur vient TOUJOURS de la route (`/map/features/:map_feature_id/voice_notes`)
# et doit être un nœud de réseau. Chaque geste répond par un Turbo Stream qui
# remplace la seule section « Notes vocales » de la fiche, sans toucher à la
# saisie en cours plus haut.
class MapVoiceNotesController < BaseController
  access_section :map
  before_action :get_feature

  def create
    @note = @feature.map_notes.new(author: current_user, noted_on: Date.current)
    @note.body = params.dig(:map_note, :body)
    audio = params.dig(:map_note, :audio)
    @note.audio.attach(recording_blob(audio)) if audio.respond_to?(:read)
    saved = @note.voice? && @note.save
    @note.errors.add(:audio, "manque : enregistre d'abord ta note") unless @note.voice?
    # Un enregistrement refusé (format, taille) ne doit pas rester en stock.
    @note.audio.blob.purge_later if !saved && @note.voice?
    respond(saved ? nil : @note, status: saved ? :ok : :unprocessable_content)
  end

  # La note d'un autre objet, ou déjà supprimée, n'existe pas ici : 404. Le
  # fichier reste (soft-delete, retrouvable dans PaperTrail).
  def destroy
    @feature.map_notes.voice.find(params[:id]).soft_delete!(validate: false)
    respond(nil)
  end

  private

  def set_presenters
    @menu_presenter = Components::MenuPresenter.new(active_primary: "map")
  end

  # Un objet qui n'est pas un nœud de réseau n'a pas de notes vocales : 404.
  def get_feature
    @feature = MapFeature.find(params[:map_feature_id])
    raise ActiveRecord::RecordNotFound unless @feature.voice_notes?
  end

  # Le blob est créé ici pour y poser la durée mesurée par le navigateur (un
  # webm de MediaRecorder n'en porte pas). Le nom du fichier est le nôtre.
  def recording_blob(upload)
    duration = params.dig(:map_note, :duration_seconds).to_f
    content_type = upload.content_type.to_s.split(";").first.presence
    extension = Rack::Mime::MIME_TYPES.invert[content_type]&.delete_prefix(".") ||
                File.extname(upload.original_filename.to_s).delete_prefix(".").presence || "webm"
    ActiveStorage::Blob.create_and_upload!(
      io: upload,
      filename: "note-vocale-#{@feature.id}-#{Time.current.strftime('%Y%m%d-%H%M%S')}.#{extension}",
      content_type: content_type,
      metadata: (duration.positive? && duration < 6.hours ? { "duration_seconds" => duration.round(1) } : {})
    )
  end

  def respond(invalid_note, status: :ok)
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace(helpers.dom_id(@feature, :voice_notes),
                                                  partial: "maps/voice_notes",
                                                  locals: { feature: @feature, invalid_note: invalid_note }),
               status: status
      end
      format.html do
        redirect_to map_path(feature: @feature.id), alert: invalid_note&.errors&.full_messages&.to_sentence
      end
    end
  end
end
