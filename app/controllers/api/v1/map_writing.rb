module Api
  module V1
    # Ce que partagent les écritures de la carte (epic #348, phase 8) :
    # les listes fermées et le rendu des 422.
    #
    # Une liste fermée accepte la clé (`existing`) OU le libellé de la base Notion
    # (« Existante », casse ignorée) : l'import reprend les valeurs Notion telles
    # quelles. Une valeur inconnue donne un 422 qui liste les clés admises, jamais
    # un « n'est pas inclus(e) dans la liste » muet.
    module MapWriting
      extend ActiveSupport::Concern

      included do
        rescue_from ActiveRecord::RecordInvalid, with: :render_record_invalid
      end

      private

      # L'objet d'une route imbriquée, `/map_features/:map_feature_id/…`.
      def map_subject = MapFeature.find(params[:map_feature_id])

      def render_record_invalid(exception)
        render_invalid(exception.record)
      end

      def render_errors(messages)
        render json: { error: "unprocessable_entity", messages: Array(messages) }, status: :unprocessable_entity
      end

      # La clé de `choices` qui correspond à `value` (clé ou libellé), ou nil
      # après avoir ajouté un message à `errors`. Une valeur vide passe telle quelle.
      def closed_value(field, value, choices, errors)
        return nil if value.blank?

        text = value.to_s.squish
        return text if choices.key?(text)

        key = choices.find { |_, label| label.to_s.casecmp?(text) }&.first
        return key if key

        errors << "#{field} « #{text} » n'est pas une valeur admise (valeurs admises : #{choices.keys.join(', ')})"
        nil
      end
    end
  end
end
