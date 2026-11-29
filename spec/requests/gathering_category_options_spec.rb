require "rails_helper"

# Chaque type de rassemblement choisit les sections de sa page (Michael,
# 2026-11-29) : ordre du jour en quatre temps, actions, notes, compte-rendu.
RSpec.describe "Options d'un type de rassemblement", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "options@les4sources.be", password: "password123") }
  let(:chantier) { GatheringCategory.create!(name: "Chantier", color: "amber") }
  let(:gathering) do
    Gathering.create!(gathering_category: chantier,
                      starts_at: Time.zone.parse("2026-12-05 09:00"),
                      ends_at: Time.zone.parse("2026-12-05 17:00"))
  end

  before { sign_in user }

  it "enregistre les options cochées depuis le formulaire du type" do
    get edit_gathering_category_path(chantier)
    expect(response.body).to include("Atelier, informations, triages, décisions", "Notes collaboratives")

    patch gathering_category_path(chantier), params: { gathering_category: {
      name: "Chantier", color: "amber",
      agenda_enabled: "0", actions_enabled: "1", notes_enabled: "1", report_enabled: "0"
    } }

    expect(chantier.reload.enabled_options).to eq(%i[actions notes])
    get gathering_category_path(chantier)
    expect(response.body).to include("Notes collaboratives")
  end

  it "montre toutes les sections quand tout est activé" do
    get gathering_path(gathering)

    expect(response.body).to include("Les points à traiter", "Ce qui est à faire", "Ce qui a été tranché",
                                     "Ce qu'on note ensemble", "Ce qui s'est dit")
  end

  it "ne montre que les sections activées pour un chantier" do
    chantier.update!(agenda_enabled: false, report_enabled: false)

    get gathering_path(gathering)

    expect(response.body).to include("Ce qui est à faire", "Ce qu'on note ensemble")
    expect(response.body).not_to include("Les points à traiter", "Ce qui a été tranché", "Ce qui s'est dit")
  end

  it "garde une section coupée qui a déjà du contenu" do
    gathering.update!(report: "<p>On a planté 40 arbres</p>")
    chantier.update!(report_enabled: false)

    get gathering_path(gathering)

    expect(response.body).to include("Ce qui s'est dit", "On a planté 40 arbres")
  end

  it "propose de choisir les options quand aucune n'est activée" do
    chantier.update!(agenda_enabled: false, actions_enabled: false, notes_enabled: false, report_enabled: false)

    get gathering_path(gathering)

    expect(response.body).to include("Aucune option n'est activée", edit_gathering_category_path(chantier))
  end
end
