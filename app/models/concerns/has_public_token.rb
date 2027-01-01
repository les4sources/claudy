# Le jeton d'une page publique, tiré à la création et unique. Les fiches
# supprimées comptent : leur jeton circule encore dans d'anciens emails.
#
#   has_public_token { SecureRandom.hex(8) }
module HasPublicToken
  extend ActiveSupport::Concern

  class_methods do
    def has_public_token(&draw)
      class_attribute :draw_public_token, default: draw, instance_accessor: false
      before_create :generate_token
    end
  end

  # Garde un jeton déjà posé, sauf s'il est à une autre fiche (copie).
  def generate_token
    self.token = self.class.draw_public_token.call while token.blank? || token_taken?
  end

  private

  def token_taken? = self.class.unscoped.where.not(id: id).exists?(token: token)
end
