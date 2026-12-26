require "rails_helper"

# Les options de la page d'un rassemblement, type par type (Michael,
# 2026-11-29) : tout activé par défaut ; une option coupée masque sa section,
# sauf sur un rassemblement qui y a déjà du contenu.
RSpec.describe GatheringCategory, "options" do
  let(:categorie) { described_class.create!(name: "Chantier", color: "amber") }
  let(:gathering) do
    Gathering.create!(gathering_category: categorie,
                      starts_at: Time.zone.parse("2026-12-05 09:00"),
                      ends_at: Time.zone.parse("2026-12-05 17:00"))
  end

  it "active toutes les options par défaut" do
    expect(categorie.enabled_options).to eq(%i[agenda actions notes report])
    expect(%i[agenda decisions actions notes report].map { |option| gathering.shows?(option) }).to all(be(true))
  end

  it "masque une section coupée tant qu'elle est vide" do
    categorie.update!(agenda_enabled: false, notes_enabled: false, report_enabled: false)

    expect(categorie.enabled_options).to eq(%i[actions])
    expect(gathering.shows?(:agenda)).to be(false)
    expect(gathering.shows?(:decisions)).to be(false)
    expect(gathering.shows?(:notes)).to be(false)
    expect(gathering.shows?(:report)).to be(false)
    expect(gathering.shows?(:actions)).to be(true)
  end

  it "garde une section coupée qui a déjà du contenu" do
    categorie.update!(agenda_enabled: false, actions_enabled: false, notes_enabled: false, report_enabled: false)
    gathering.update!(notes: "<p>Outils à rapporter</p>", report: "<p>Bonne journée</p>")
    gathering.agenda_items.create!(title: "Bois", list: "informations", author: Human.create!(name: "Seb"))
    gathering.gathering_actions.create!(label: "Ranger la grange")

    expect(%i[agenda actions notes report].map { |option| gathering.shows?(option) }).to all(be(true))
    expect(gathering.shows?(:decisions)).to be(false)
  end

  it "garde les réglages de son type sur un rassemblement, même le type supprimé" do
    categorie.update!(agenda_enabled: false)
    categorie.soft_delete!(validate: false)

    orphan = Gathering.find(gathering.id)
    expect(orphan.gathering_category).to eq(categorie)
    expect([orphan.shows?(:agenda), orphan.shows?(:notes)]).to eq([false, true])
  end
end
