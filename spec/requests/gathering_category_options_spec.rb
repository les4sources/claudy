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

    expect(inertia.props[:options]).to eq("agenda" => true, "decisions" => true, "actions" => true,
                                          "notes" => true, "report" => true)
    expect(inertia.props[:lists].map { |list| list["key"] }).to eq(AgendaItem.lists.keys)
  end

  it "ne montre que les sections activées pour un chantier" do
    chantier.update!(agenda_enabled: false, report_enabled: false)

    get gathering_path(gathering)

    expect(inertia.props[:options]).to eq("agenda" => false, "decisions" => false, "actions" => true,
                                          "notes" => true, "report" => false)
    expect(inertia.props[:lists]).to eq([])
  end

  it "garde une section coupée qui a déjà du contenu" do
    gathering.update!(report: "<p>On a planté 40 arbres</p>")
    chantier.update!(report_enabled: false)

    get gathering_path(gathering)

    expect(inertia.props[:options]["report"]).to be(true)
    expect(inertia.props[:reportHtml]).to include("On a planté 40 arbres")
  end

  it "propose de choisir les options quand aucune n'est activée" do
    chantier.update!(agenda_enabled: false, actions_enabled: false, notes_enabled: false, report_enabled: false)

    get gathering_path(gathering)

    expect(inertia.props[:options].values).to all(be(false))
    expect(inertia.props[:urls]["category"]).to eq(edit_gathering_category_path(chantier))
  end

  it "enregistre la nature d'une catégorie" do
    category = GatheringCategory.create!(name: "Congés", color: "sky")

    patch gathering_category_path(category), params: { gathering_category: { kind: "holiday" } }

    expect(category.reload.kind).to eq("holiday")
  end
end
