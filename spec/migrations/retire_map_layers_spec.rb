require "rails_helper"
require Rails.root.join("db/migrate/20261229120000_retire_map_layers_and_enrich_network_notes.rb")

# La carte allégée (Michael, 2026-12-29) : trois couches quittent la carte avec
# leurs objets, et la consigne d'un nœud passe dans ses notes mises en forme.
RSpec.describe RetireMapLayersAndEnrichNetworkNotes do
  let(:point) { { "type" => "Point", "coordinates" => [4.905, 50.34] } }
  let(:migration) { described_class.new }
  let(:water) { MapLayer.ensure_networks!.find { |layer| layer.network == "water" } }

  def run(direction) = ActiveRecord::Migration.suppress_messages { migration.public_send(direction) }

  # Les lignes d'avant : les modèles d'aujourd'hui refuseraient ces types.
  def old_feature(kind:, layer_id:, **attrs)
    described_class::Feature.create!(feature_kind: kind, map_layer_id: layer_id, geometry: point, **attrs)
  end

  def node(description: nil, instructions: nil)
    old_feature(kind: "node", layer_id: water.id, description_i18n: { "fr" => description }.compact,
                properties: { "node_type" => "valve", "instructions" => instructions }.compact)
  end

  it "retire les trois couches, leurs objets, leurs tâches et leurs notes, et sait les rendre" do
    layer = described_class::Layer.create!(kind: "plants", name: "Plantes nourricières")
    plant_point = old_feature(kind: "plant", layer_id: layer.id)
    kept = MapLayer.for_kind(:management).map_features.create!(feature_kind: "point", geometry: point)
    kept_task = MapTask.create!(subject: kept, label: "Fauche", months: [6])
    now = Time.current
    task_ids = MapTask.insert_all!([["Plant", 1], ["MapFeature", plant_point.id]].map do |type, id|
      { subject_type: type, subject_id: id, label: "Taille", sector: "nourricier", created_at: now, updated_at: now }
    end).pluck("id")

    run(:up)
    expect(layer.reload.deleted_at).to be_present
    expect(plant_point.reload.deleted_at).to be_present
    expect(MapTask.all).to contain_exactly(kept_task)
    expect(MapFeature.all).to include(kept)

    run(:down)
    expect(layer.reload.deleted_at).to be_nil
    expect(plant_point.reload.deleted_at).to be_nil
    expect(described_class::Feature.connection.select_value("SELECT count(*) FROM map_tasks WHERE id IN (#{task_ids.join(',')}) AND deleted_at IS NULL").to_i).to eq(2)
  end

  it "laisse supprimé, au retour, ce qui l'était déjà avant" do
    layer = described_class::Layer.create!(kind: "design", name: "Essais")
    gone = old_feature(kind: "zone", layer_id: layer.id, deleted_at: 1.year.ago)
    run(:up)
    run(:down)
    expect(gone.reload.deleted_at).to be_present
  end

  it "met la consigne en tête des notes, et tout le texte en paragraphes" do
    both = node(description: "Pression < 3 bar", instructions: "Un quart de tour\nvers la droite")
    alone = node(instructions: "Levier vers le bas")
    empty = node
    run(:up)

    feature = MapFeature.find(both.id)
    expect(feature.description(:fr)).to eq("<p><strong>Consigne</strong></p><p>Un quart de tour\n<br />vers la droite</p><p>Pression &lt; 3 bar</p>")
    expect(feature.properties).to eq("node_type" => "valve")
    expect(MapFeature.find(alone.id).description_text(:fr)).to eq("Consigne\n\nLevier vers le bas")
    expect(MapFeature.find(empty.id).description_i18n).to eq({})
  end
end
