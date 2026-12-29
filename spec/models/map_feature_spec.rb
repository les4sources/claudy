require "rails_helper"

# Epic #348, phase 2 — le modèle commun de tout ce qui se dessine sur la carte.
RSpec.describe MapFeature, type: :model do
  let(:layer) { MapLayer.for_kind(:management) }
  let(:ring) { [[4.905, 50.340], [4.906, 50.340], [4.906, 50.341], [4.905, 50.340]] }

  def feature(geometry, **attrs)
    MapFeature.new({ map_layer: layer, feature_kind: "zone", geometry: geometry }.merge(attrs))
  end

  describe "la géométrie" do
    it "accepte un Point, une LineString et un Polygon GeoJSON" do
      expect(feature({ "type" => "Point", "coordinates" => [4.9, 50.34] }, feature_kind: "point")).to be_valid
      expect(feature({ "type" => "LineString", "coordinates" => [[4.9, 50.34], [4.91, 50.341]] }, feature_kind: "path")).to be_valid
      expect(feature({ "type" => "Polygon", "coordinates" => [ring] })).to be_valid
    end

    it "accepte le GeoJSON en chaîne, comme l'envoie le champ caché" do
      f = feature({ "type" => "Point", "coordinates" => [4.9, 50.34] }.to_json, feature_kind: "point")
      expect(f).to be_valid
      expect(f.geometry).to eq("type" => "Point", "coordinates" => [4.9, 50.34])
    end

    it "refuse le reste" do
      [
        nil,
        {},
        "pas du json",
        { "type" => "MultiPolygon", "coordinates" => [[ring]] },
        { "type" => "Point", "coordinates" => [4.9] },
        { "type" => "Point", "coordinates" => [400, 50] },
        { "type" => "LineString", "coordinates" => [[4.9, 50.34]] },
        { "type" => "Polygon", "coordinates" => [ring[0..2]] },
        { "type" => "Polygon", "coordinates" => [ring[0..2] + [[4.0, 50.0]]] }
      ].each do |geometry|
        expect(feature(geometry)).not_to be_valid, "#{geometry.inspect} aurait dû être refusé"
      end
    end
  end

  describe "le nom et la description" do
    it "se replient sur le français" do
      f = feature({ "type" => "Point", "coordinates" => [4.9, 50.34] },
                  name_i18n: { "fr" => "Le verger", "nl" => "De boomgaard" },
                  description_i18n: { "fr" => "Pommiers" })
      expect(f.name(:nl)).to eq("De boomgaard")
      expect(f.name(:en)).to eq("Le verger")
      expect(f.description(:nl)).to eq("Pommiers")
    end
  end

  it "déduit le type d'objet de la géométrie" do
    expect(MapFeature.kind_for_geometry("type" => "Polygon")).to eq("zone")
    expect(MapFeature.kind_for_geometry("type" => "LineString")).to eq("path")
    expect(MapFeature.kind_for_geometry("type" => "Point")).to eq("point")
  end

  it "refuse une pièce jointe qui n'est pas une photo" do
    f = feature({ "type" => "Point", "coordinates" => [4.9, 50.34] }, feature_kind: "point")
    f.photos.attach(io: StringIO.new("%PDF-1.4"), filename: "plan.pdf", content_type: "application/pdf")
    expect(f).not_to be_valid
    expect(f.errors[:photos].join).to include("plan.pdf")
  end
end

RSpec.describe MapLayer, type: :model do
  it "crée la couche unique d'un type à la demande, une seule fois" do
    first = MapLayer.for_kind(:management)
    expect(MapLayer.for_kind("management")).to eq(first)
    expect(first.name).to eq("Gestion")
    expect(MapLayer.where(kind: "management").count).to eq(1)
  end

  it "refuse une seconde couche pour un type unique, pas pour un réseau" do
    MapLayer.for_kind(:management)
    expect(MapLayer.new(kind: "management", name: "Bis")).not_to be_valid

    MapLayer.create!(kind: "network", name: "Eau")
    expect(MapLayer.new(kind: "network", name: "Électricité")).to be_valid
  end

  it "garantit en base une seule couche vivante par type unique" do
    MapLayer.for_kind(:management)
    duplicate = MapLayer.new(kind: "management", name: "Gestion bis")
    expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    expect(MapLayer.for_kind(:management)).to be_persisted
  end

  it "refuse un type inconnu" do
    expect { MapLayer.for_kind(:inconnu) }.to raise_error(ArgumentError)
    expect { MapLayer.for_kind(:network) }.to raise_error(ArgumentError)
  end
end

RSpec.describe MapFeature, ".photo_source" do
  it "sert l'original quand libvips manque, la variante sinon" do
    feature = MapFeature.new
    feature.photos.attach(io: StringIO.new("x"), filename: "a.png", content_type: "image/png")
    photo = feature.photos.first

    allow(MapFeature).to receive(:image_variants?).and_return(false)
    expect(MapFeature.photo_source(photo, :thumb)).to eq(photo)

    allow(MapFeature).to receive(:image_variants?).and_return(true)
    expect(MapFeature.photo_source(photo, :thumb)).to be_a(ActiveStorage::VariantWithRecord)
  end
end

RSpec.describe MapFeature, "photos HEIC" do
  let(:layer) { MapLayer.for_kind(:management) }
  let(:point) { { "type" => "Point", "coordinates" => [4.905, 50.340] } }

  def feature_with(content_type, filename)
    feature = layer.map_features.new(feature_kind: "point", geometry: point)
    feature.photos.attach(io: StringIO.new("x"), filename: filename, content_type: content_type)
    feature
  end

  it "refuse un HEIC avec un message clair quand le serveur ne sait pas le convertir" do
    allow(MapFeature).to receive(:heic_supported?).and_return(false)
    feature = feature_with("image/heic", "IMG_0001.HEIC")
    expect(feature).not_to be_valid
    expect(feature.errors[:photos].join).to include("IMG_0001.HEIC", "HEIC", "JPEG")
  end

  it "accepte un HEIC quand libvips sait le décoder" do
    allow(MapFeature).to receive(:heic_supported?).and_return(true)
    expect(feature_with("image/heic", "IMG_0001.HEIC")).to be_valid
  end

  it "accepte toujours le JPEG" do
    allow(MapFeature).to receive(:heic_supported?).and_return(false)
    expect(feature_with("image/jpeg", "photo.jpg")).to be_valid
  end
end

# Vidéos (Michael, 2026-12-29) : rangées avec les photos, lues sans conversion.
RSpec.describe MapFeature, "vidéos" do
  def feature_with(content_type, filename)
    feature = MapLayer.for_kind(:management).map_features.new(feature_kind: "point", geometry: { "type" => "Point", "coordinates" => [4.905, 50.34] })
    feature.photos.attach(io: StringIO.new("x"), filename: filename, content_type: content_type)
    feature
  end

  it "accepte MP4, MOV et WebM, refuse le reste en le nommant" do
    { "video/mp4" => "a.mp4", "video/quicktime" => "a.mov", "video/webm" => "a.webm" }.each do |type, name|
      expect(feature_with(type, name)).to be_valid, name
    end
    feature = feature_with("video/x-msvideo", "vieux.avi")
    expect(feature).not_to be_valid
    expect(feature.errors[:photos].join).to include("vieux.avi", "MP4, MOV ou WebM")
  end

  it "refuse un fichier de plus de 200 Mo" do
    feature = feature_with("video/mp4", "long.mp4")
    feature.photos.first.blob.byte_size = 201.megabytes
    expect(feature).not_to be_valid
    expect(feature.errors[:photos].join).to include("long.mp4", "200 Mo")
  end
end

# Les notes d'un réseau sont mises en forme ; ailleurs, du texte brut.
RSpec.describe MapFeature, "notes d'un réseau" do
  let(:water) { MapLayer.ensure_networks!.find { |layer| layer.network == "water" } }
  let(:point) { { "type" => "Point", "coordinates" => [4.905, 50.34] } }

  def notes(text, layer: water, kind: "node")
    layer.map_features.create!(feature_kind: kind, geometry: point, name_i18n: { "fr" => "V1" }, description_i18n: { "fr" => text })
  end

  it "garde la mise en forme et écarte scripts, images et fichiers" do
    node = notes(%(<p>Un <strong>quart</strong> de tour</p><script>alert(1)</script><img src="x" onerror="y"><p onclick="z">Fin</p>))
    expect(node.description(:fr)).to include("<strong>quart</strong>", "<p>Fin</p>")
    expect(node.description(:fr)).not_to match(/script|img|onclick|onerror/)
  end

  it "met un texte brut en paragraphes, sans prendre « < 3 bar » pour une balise" do
    node = notes("Pression < 3 bar\n\nPurger l'hiver")
    expect(node.description(:fr)).to include("<p>Pression &lt; 3 bar</p>")
    expect(node.description_text(:fr)).to eq("Pression < 3 bar\n\nPurger l'hiver")
    expect { node.save! }.not_to(change { node.reload.description(:fr) })
  end

  it "vide des notes où rien ne se lit" do
    expect(notes("<p><br></p>").description_i18n["fr"]).to eq("")
  end

  it "ne touche pas au texte d'une autre couche" do
    welcome = notes("Ouvert <b>tôt</b>", layer: MapLayer.for_kind(:welcome), kind: "point")
    expect(welcome.description(:fr)).to eq("Ouvert <b>tôt</b>")
  end
end

# Epic #348, phase 10 — un nœud UniFi porte l'identifiant de son équipement
# dans le GeoJSON, pour que la carte lui pose sa pastille de statut.
RSpec.describe MapFeature, "#as_geojson d'un nœud UniFi" do
  let(:ethernet) { MapLayer.ensure_networks!.find { |layer| layer.network == "ethernet" } }
  let(:point) { { "type" => "Point", "coordinates" => [4.905, 50.34] } }

  it "porte l'équipement et l'identifiant UniFi" do
    node = ethernet.map_features.create!(feature_kind: "node", geometry: point,
                                         properties: { "equipment" => "unifi", "unifi_device_id" => "F4E2C6C23F13" })

    expect(node.unifi_device_id).to eq("F4E2C6C23F13")
    expect(node.as_geojson[:properties]).to include(network: "ethernet", equipment: "unifi",
                                                    unifi_device_id: "F4E2C6C23F13")
  end

  it "n'ajoute rien à un nœud classique" do
    node = ethernet.map_features.create!(feature_kind: "node", geometry: point, properties: { "node_type" => "switch" })

    expect(node.as_geojson[:properties]).not_to have_key(:unifi_device_id)
  end
end
