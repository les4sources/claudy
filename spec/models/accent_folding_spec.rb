require "rails_helper"

RSpec.describe AccentFolding do
  it "plie casse et accents de la même façon en Ruby et en SQL" do
    expect(described_class.fold("Néflier d'Allemagne — Chevêche")).to eq("neflier d'allemagne — cheveche")

    folded = ActiveRecord::Base.connection.select_value(
      "SELECT #{described_class.sql(ActiveRecord::Base.connection.quote('Néflier ÇÀ Œuf'))}"
    )
    expect(folded).to eq(described_class.fold("Néflier ÇÀ Œuf"))
  end

  it "échappe les jokers LIKE de la saisie" do
    expect(described_class.pattern("50%_é")).to eq("%50\\%\\_e%")
  end

  it "trouve un objet de la carte sans accents ni majuscules" do
    feature = MapLayer.for_kind(:management).map_features.create!(
      feature_kind: "point", name_i18n: { "fr" => "Néflier Géant" }, geometry: { "type" => "Point", "coordinates" => [4.905, 50.34] }
    )
    expect(Maps::Search.new(mode: "management", query: "neflier geant").feature_ids).to eq([feature.id])
  end
end
