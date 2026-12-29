# La carte allégée (Michael, 2026-12-29).
#
# 1. Les couches « Plantes nourricières », « Aménagements à l'essai » et
#    « Bio-indicatrices » quittent la carte avec leurs objets, leurs tâches et
#    leurs notes datées : soft-delete, à une date fixe qui permet de les
#    retrouver (et de les rendre avec `down`). Les tables des plantes et des
#    espèces restent, sans écran.
# 2. Les notes des réseaux deviennent du texte mis en forme (HTML), et la
#    « Consigne : où et comment couper » passe en tête de ces notes.
class RetireMapLayersAndEnrichNetworkNotes < ActiveRecord::Migration[8.1]
  RETIRED_AT = Time.utc(2026, 12, 29, 12, 0, 0)
  KINDS = %w[plants design bioindicators].freeze

  class Layer < ActiveRecord::Base
    self.table_name = "map_layers"
  end

  class Feature < ActiveRecord::Base
    self.table_name = "map_features"
  end

  def up
    layers = Layer.where(kind: KINDS)
    features = Feature.where(map_layer_id: layers.select(:id))
    %w[map_tasks map_notes].each do |table|
      execute <<~SQL.squish
        UPDATE #{table} SET deleted_at = #{retired_at}
        WHERE deleted_at IS NULL
          AND (subject_type = 'Plant' OR (subject_type = 'MapFeature' AND subject_id IN (#{features.select(:id).to_sql})))
      SQL
    end
    features.where(deleted_at: nil).update_all(deleted_at: RETIRED_AT)
    layers.where(deleted_at: nil).update_all(deleted_at: RETIRED_AT)

    network_features.find_each do |feature|
      descriptions = feature.description_i18n.to_h.transform_values { |text| to_html(text) }
      instructions = feature.properties.to_h["instructions"].to_s.strip
      if instructions.present?
        descriptions["fr"] = "<p><strong>Consigne</strong></p>#{to_html(instructions)}#{descriptions['fr']}"
      end
      properties = feature.properties.to_h.except("instructions")
      next if descriptions == feature.description_i18n && properties == feature.properties

      feature.update_columns(description_i18n: descriptions, properties: properties)
    end
  end

  # Les couches et leurs objets reviennent ; les notes redeviennent du texte
  # brut, la consigne reste dedans.
  def down
    network_features.find_each do |feature|
      feature.update_columns(description_i18n: feature.description_i18n.to_h.transform_values { |html| to_text(html) })
    end
    %w[map_layers map_features map_tasks map_notes].each do |table|
      execute "UPDATE #{table} SET deleted_at = NULL WHERE deleted_at = #{retired_at}"
    end
  end

  private

  def retired_at = connection.quote(RETIRED_AT.to_fs(:db))

  def network_features = Feature.where(map_layer_id: Layer.where(kind: "network").select(:id))

  def to_html(text)
    text = text.to_s.strip
    return "" if text.empty?

    ActionController::Base.helpers.simple_format(ERB::Util.html_escape(text), {}, sanitize: false).to_s
  end

  def to_text(html) = html.present? ? ActionText::Content.new(html).to_plain_text.strip : ""
end
