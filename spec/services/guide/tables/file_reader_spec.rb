require "rails_helper"
require Rails.root.join("lib/xlsx/writer")

RSpec.describe Guide::Tables::FileReader do
  it "lit un .xlsx en lignes de texte, sans les lignes vides" do
    file = Xlsx::Writer.call(sheet: "Passation", header: ["Pôle", "", "Coût"], rows: [[], ["technique", "", "12"]])
    sheet = described_class.call(file, "passation.xlsx").first
    expect(sheet.name).to eq("Passation")
    expect(sheet.rows).to eq([["Pôle", "", "Coût"], ["technique", "", "12"]])
  end

  it "lit un CSV en point-virgule, même en Windows-1252" do
    csv = "Pôle;Qui\ntechnique;Séb\n".encode("Windows-1252")
    expect(described_class.call(csv, "export.csv").first.rows).to eq([%w[Pôle Qui], %w[technique Séb]])
  end

  it "dit pourquoi un fichier ne se lit pas" do
    expect { described_class.call("x", "vieux.xls") }.to raise_error(described_class::Unreadable, /\.xlsx ou en \.ods/)
    expect { described_class.call("x", "photo.jpg") }.to raise_error(described_class::Unreadable, /\.csv/)
    expect { described_class.call("", "vide.csv") }.to raise_error(described_class::Unreadable, /aucune donnée/)
  end
end
