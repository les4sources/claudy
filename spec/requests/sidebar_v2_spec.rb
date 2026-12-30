require "rails_helper"

# La barre latérale de la nouvelle interface, réorganisée le 2026-11-29
# (Michael) : Aujourd'hui, Accueil, Sourciers (Cycles, Rassemblements, Projets,
# Comptes), Guide, Documents, Événements, Argent (Situation, Comptabilité). « Accueil » et
# « Situation » portent leurs écrans en ONGLETS sur la page.
RSpec.describe "Barre latérale de la nouvelle interface", type: :request do
  let(:user) { User.create!(email: "side@les4sources.be", password: "password123") }

  before { sign_in user }

  it "suit l'ordre voulu, avec la carte et sans le tableau de bord" do
    get stays_path

    expect(sidebar.pluck("label")).to eq(
      ["Aujourd’hui", "Accueil", "Agenda", "Cycles", "Rassemblements", "Projets", "Comptes", "Carte", "Guide", "Documents", "Événements",
       "Situation", "Comptabilité", "Activité récente", "Paramètres"]
    )
    expect(shell["groups"].pluck("label").compact).to eq(%w[Sourciers Argent])
  end

  it "allume « Carte » sur la carte du domaine" do
    get map_path

    expect(current_sidebar_label).to eq("Carte")
  end

  it "montre les onglets d'Accueil sur chacun de ses écrans" do
    expected = ["Agenda", "Séjours", "Activités", "Cuisine", "Coworking", "Bons cadeaux", "Clients", "Ligne de garde", "Reporting"]
    {
      root_path => "Agenda", stays_path => "Séjours", experience_bookings_path => "Activités",
      kitchen_orders_path => "Cuisine", gift_vouchers_path => "Bons cadeaux", customers_path => "Clients", on_call_path => "Ligne de garde",
      reports_path => "Reporting"
    }.each do |path, tab|
      get path

      expect(subnav_labels(:home)).to eq(expected), path
      expect(current_subnav_label(:home)).to eq(tab), path
      expect(current_sidebar_label).to eq("Accueil"), path
    end
  end

  it "montre la barre des Paramètres dès leur porte d'entrée, les activités" do
    [experiences_path, new_experience_path].each do |path|
      get path

      expect(subnav_labels(:settings)).to include("Expériences", "Cuisine", "Tarifs", "Accès", "Équipe"), path
      expect(current_subnav_label(:settings)).to eq("Expériences"), path
      expect(current_sidebar_label).to eq("Paramètres"), path
      expect(shell["title"]).to eq("Paramètres"), path
    end
  end

  it "range Facturation et Paiements sous Situation, plus sous Accueil" do
    [finance_situation_path, finance_situation_vat_cost_path, invoicing_path, payments_path].each do |path|
      get path

      expect(subnav_labels(:situation)).to eq(["Situation financière", "Coût de la TVA", "Facturation", "Paiements"]), path
      expect(subnav(:home)).to be_nil, path
    end
  end

  it "sort la Ligne de garde des Cycles" do
    get organisation_path

    expect(subnav_labels(:organisation)).not_to include("Ligne de garde")
  end

  # `components/shell` dessine ces noms : un pictogramme inconnu laisserait un vide.
  it "ne nomme que des pictogrammes du design system" do
    glyphs = Rails.root.join("app/frontend/components/ui/glyphs.ts").read[/export const ICONS = \{\n(.*?)\n\} as const/m, 1].scan(/^  (\w+):/).flatten
    get finance_accounting_path
    named = (sidebar + shell["account"]["links"] + subnav(:accounting)["entries"]).filter_map { |entry| entry["icon"] }

    get command_search_path
    named += response.parsed_body["groups"].flat_map { |group| group["items"] }.filter_map { |item| item["icon"] }

    expect(named.uniq - glyphs).to be_empty
  end
end
