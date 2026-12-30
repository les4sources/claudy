# Un fichier joint à un message : photo, vidéo, PDF ou tout autre document.
# `preview` est l'aperçu léger que le navigateur de l'envoyeur a dessiné (photo
# réduite, première page d'un PDF, image d'une vidéo) : le serveur n'a ni
# libvips ni lecteur de PDF.
#
# Comme les Documents, un fichier ne sort jamais par une adresse publique
# d'Active Storage : `Chat::FilesController` vérifie l'accès à la conversation.
# == Schema Information
#
# Table name: chat_files
#
#  id         :bigint           not null, primary key
#  height     :integer
#  kind       :string           not null
#  name       :string           not null
#  position   :integer          default(0), not null
#  width      :integer
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  message_id :bigint           not null
#
# Indexes
#
#  index_chat_files_on_message_id  (message_id)
#
# Foreign Keys
#
#  fk_rails_...  (message_id => chat_messages.id) ON DELETE => cascade
#
class ChatFile < ApplicationRecord
  MAX_SIZE = 200.megabytes
  MAX_PER_MESSAGE = 10
  # Ni SVG ni HTML : affichés tels quels, ils exécuteraient du code.
  IMAGE_TYPES = %w[image/png image/jpeg image/gif image/webp image/avif].freeze
  VIDEO_TYPES = HasMapPhotos::VIDEO_CONTENT_TYPES
  KINDS = %w[image video pdf doc].freeze

  belongs_to :message, class_name: "ChatMessage", inverse_of: :files
  has_one_attached :file
  has_one_attached :preview

  before_validation :read_file
  validates :kind, inclusion: { in: KINDS }
  validate :file_fits

  def self.kind_for(content_type)
    return "image" if IMAGE_TYPES.include?(content_type)
    return "video" if VIDEO_TYPES.include?(content_type)

    content_type == "application/pdf" ? "pdf" : "doc"
  end

  private

  def read_file
    return unless file.attached?

    self.name = name.to_s.tr("/\\", " ").squish.presence || file.filename.to_s
    self.kind = self.class.kind_for(file.blob.content_type)
  end

  def file_fits
    return errors.add(:base, "Le fichier manque") unless file.attached?
    return if file.blob.byte_size <= MAX_SIZE

    errors.add(:base, "« #{name} » dépasse #{MAX_SIZE / 1.megabyte} Mo")
  end
end
