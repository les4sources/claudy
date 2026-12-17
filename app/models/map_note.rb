# Une note datée de la carte du domaine (epic #348, phase 7) : « 12 mars :
# bourgeons gelés ». Elle porte sur une plante — ou sur n'importe quel objet de
# la carte. La fiche les liste de la plus récente à la plus ancienne.
class MapNote < ApplicationRecord
  # Liste FERMÉE : le type polymorphe ne vient jamais d'un paramètre, et quand
  # il est lu (`subject`, `with_live_subject`), c'est forcément l'un de ceux-ci.
  SUBJECT_TYPES = %w[MapFeature Plant].freeze

  has_paper_trail
  has_soft_deletion default_scope: true

  belongs_to :subject, polymorphic: true
  belongs_to :author, class_name: "User", optional: true
  # Une note VOCALE (Michael, 2026-12-17) : enregistrée au micro sur la fiche
  # d'un nœud de réseau, « la vanne est derrière le bac, tourner deux fois ».
  # Le texte devient alors facultatif.
  has_one_attached :audio

  # Ce que les navigateurs enregistrent (MediaRecorder : webm/opus sur Chrome
  # et Firefox, mp4/aac sur Safari) et ce qu'un téléphone envoie comme mémo.
  # Marcel lit parfois un webm ou un mp4 sans image comme une vidéo.
  AUDIO_CONTENT_TYPES = %w[audio/webm audio/ogg audio/mp4 audio/x-m4a audio/aac audio/mpeg audio/wav audio/x-wav
                           video/webm video/mp4].freeze
  MAX_AUDIO_SIZE = 25.megabytes

  # Le défaut de la base (`CURRENT_DATE`) n'est pas visible d'un objet Ruby
  # neuf : on le pose ici, pour que la fiche l'affiche avant l'enregistrement.
  after_initialize { self.noted_on ||= Date.current if new_record? }
  # La colonne `body` est NOT NULL : une note vocale sans légende y garde une
  # chaîne vide plutôt que d'imposer une migration.
  before_validation { self.body = body.to_s.strip.presence || ("" if voice?) }

  validates :body, presence: true, unless: :voice?
  validate :audio_is_a_recording
  validates :noted_on, presence: true
  validates :subject_type, inclusion: { in: SUBJECT_TYPES }

  scope :recent_first, -> { order(noted_on: :desc, created_at: :desc, id: :desc) }
  scope :voice, -> { joins(:audio_attachment) }

  def voice? = audio.attached?

  # La durée mesurée par le navigateur à l'enregistrement, en secondes : un
  # webm de MediaRecorder n'en porte pas, le lecteur afficherait « Infinity ».
  def duration_seconds
    value = audio.attached? ? audio.blob.metadata["duration_seconds"] : nil
    value.to_f.positive? ? value.to_f : nil
  end

  # Les notes dont le porteur est VIVANT (cf. `MapTask.with_live_subject`).
  def self.with_live_subject
    SUBJECT_TYPES.map { |type| where(subject_type: type, subject_id: type.constantize.select(:id)) }.reduce(:or)
  end

  private

  def audio_is_a_recording
    return unless audio.attached?

    errors.add(:audio, "n'est pas un enregistrement audio lisible") unless AUDIO_CONTENT_TYPES.include?(audio.blob.content_type.to_s.split(";").first)
    errors.add(:audio, "dépasse #{MAX_AUDIO_SIZE / 1.megabyte} Mo") if audio.blob.byte_size.to_i > MAX_AUDIO_SIZE
  end
end
