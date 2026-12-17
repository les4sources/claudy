require "rails_helper"

RSpec.describe Guide::Tables::People do
  let!(:seb) { Human.create!(name: "Sébastien Durand") }
  let!(:mag) { Human.create!(name: "Magali") }
  let!(:marc) { Human.create!(name: "Marc Lenoir") }
  let!(:marie) { Human.create!(name: "Marie Lenoir") }

  it "sépare les noms et les rapproche des personnes de Claudy" do
    expect(described_class.new.resolve("Mag et Seb")).to eq([mag.id, seb.id])
    expect(described_class.new.resolve("magali, Marc Lenoir & Aquatech")).to eq([mag.id, marc.id, "Aquatech"])
  end

  it "garde le nom tel quel quand plusieurs personnes y répondent" do
    expect(described_class.new.resolve("Mar")).to eq(["Mar"])
    expect(described_class.new.resolve([seb.id, "Marie"])).to eq([seb.id, marie.id])
  end
end
