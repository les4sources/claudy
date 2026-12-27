require "rails_helper"

# La barre latérale de la nouvelle interface, réorganisée le 2026-11-29
# (Michael) : Aujourd'hui, Accueil, Sourciers (Cycles, Rassemblements, Projets,
# Comptes), Guide, Documents, Argent (Situation, Comptabilité). « Accueil » et
# « Situation » portent leurs écrans en ONGLETS sur la page.
RSpec.describe "Barre latérale de la nouvelle interface", type: :request do
  let(:user) { User.create!(email: "side@les4sources.be", password: "password123", new_interface: true) }

  before { sign_in user }

  def page
    Nokogiri::HTML(response.body)
  end

  def sidebar_labels
    page.css(".ui-side .ui-nav a .ui-nav-t").map { |node| node.text.strip }
  end

  def tabs(section)
    page.css("#subnav-#{section} ul > li > a").map { |node| node.text.strip }
  end

  def current_tab(section)
    page.at_css("#subnav-#{section} a[aria-current='page']")&.text&.strip
  end

  it "suit l'ordre voulu, avec la carte et sans le tableau de bord" do
    get stays_path

    expect(sidebar_labels).to eq(
      ["Aujourd’hui", "Accueil", "Agenda", "Cycles", "Rassemblements", "Projets", "Comptes", "Carte", "Guide", "Documents",
       "Situation", "Comptabilité", "Activité récente", "Paramètres"]
    )
    expect(page.css(".ui-side .ui-nav-g[aria-label]").map { |group| group["aria-label"] }).to eq(%w[Sourciers Argent])
  end

  it "allume « Carte » sur la carte du domaine" do
    get map_path

    expect(page.at_css(".ui-side a[aria-current='page'] .ui-nav-t")&.text).to eq("Carte")
  end

  it "montre les onglets d'Accueil sur chacun de ses écrans" do
    expected = ["Agenda", "Séjours", "Activités", "Cuisine", "Coworking", "Bons cadeaux", "Clients", "Ligne de garde", "Reporting"]
    {
      root_path => "Agenda", stays_path => "Séjours", experience_bookings_path => "Activités",
      kitchen_orders_path => "Cuisine", gift_vouchers_path => "Bons cadeaux", customers_path => "Clients", on_call_path => "Ligne de garde",
      reports_path => "Reporting"
    }.each do |path, tab|
      get path

      expect(tabs(:home)).to eq(expected), path
      expect(current_tab(:home)).to eq(tab), path
      expect(page.at_css(".ui-side a[aria-current='page'] .ui-nav-t")&.text).to eq("Accueil"), path
    end
  end

  it "montre la barre des Paramètres dès leur porte d'entrée, les activités" do
    [experiences_path, new_experience_path].each do |path|
      get path

      expect(tabs(:settings)).to include("Expériences", "Cuisine", "Tarifs", "Accès", "Équipe"), path
      expect(page.at_css("#subnav-settings a.bg-teal-100")&.text&.strip).to eq("Expériences"), path
      expect(page.at_css(".ui-side a[aria-current='page'] .ui-nav-t")&.text).to eq("Paramètres"), path
      expect(page.at_css(".ui-mtop-t")&.text&.strip).to eq("Paramètres"), path
    end
  end

  it "range Facturation et Paiements sous Situation, plus sous Accueil" do
    [finance_situation_path, invoicing_path, payments_path].each do |path|
      get path

      expect(tabs(:situation)).to eq(["Situation financière", "Facturation", "Paiements"]), path
      expect(page.at_css("#subnav-home")).to be_nil, path
    end
  end

  it "sort la Ligne de garde des Cycles" do
    get organisation_path

    expect(page.at_css("#subnav-organisation").text).not_to include("Ligne de garde")
  end

end
