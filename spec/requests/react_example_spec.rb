require "rails_helper"

# Écrans React de la nouvelle interface (Inertia, 2026-12-15) : l'écran
# d'exemple prouve le branchement de bout en bout (contrôleur Rails → page
# React), et l'ancienne interface ne doit rien en voir. docs/ecrans-react.md.
RSpec.describe "Écran d'exemple React", type: :request do
  include Devise::Test::IntegrationHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:human) { Human.create!(name: "Malau Hulet", email: "malau@les4sources.be") }
  let(:user) { User.create!(email: "react@les4sources.be", password: "password123", human_id: human.id) }

  before { travel_to Date.new(2026, 12, 15) }

  def stay_for(name, arrival:, status: "confirmed")
    customer = Customers::UpsertByEmail.call(email: "#{name.parameterize}@example.com",
                                             attrs: { customer_type: "organization", organization_name: name })
    Stay.create!(customer: customer, source: "manual", status: status,
                 arrival_date: arrival, departure_date: arrival + 2)
  end

  context "Sourcier" do
    before { sign_in user }

    it "rend la page React avec ses props, en camelCase" do
      soon = stay_for("Scouts de Namur", arrival: Date.new(2026, 12, 18))
      stay_for("Plus tard", arrival: Date.new(2027, 1, 20))
      stay_for("Annulé", arrival: Date.new(2026, 12, 19), status: "canceled")
      stay_for("Déjà passé", arrival: Date.new(2026, 12, 1))

      get react_example_path

      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("react_example/show")
      expect_inertia.to have_props(days: 14, dayChoices: [7, 14, 30])
      expect(inertia.props[:currentUser]).to eq("name" => "Malau Hulet", "firstName" => "Malau")
      arrivals = inertia.props[:arrivals].map(&:deep_stringify_keys)
      expect(arrivals.map { |a| a["name"] }).to eq(["Scouts de Namur"])
      expect(arrivals.first).to include("id" => soon.id, "url" => stay_path(soon),
                                        "status" => { "kind" => "ok", "label" => "Confirmé" })
    end

    it "change de période par une visite Inertia (JSON, sans recharger la page)" do
      stay_for("Dans trois semaines", arrival: Date.new(2027, 1, 5))

      get react_example_path(jours: 30), headers: { "X-Inertia" => "true", "X-Inertia-Version" => InertiaRails.configuration.version.to_s }

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("application/json")
      page = response.parsed_body
      expect(page["component"]).to eq("react_example/show")
      expect(page["props"]["days"]).to eq(30)
      expect(page["props"]["arrivals"].map { |a| a["name"] }).to eq(["Dans trois semaines"])
    end

    it "ignore une période inconnue" do
      get react_example_path(jours: 365)

      expect_inertia.to have_props(days: 14)
    end

    it "demande un rechargement complet quand les assets ont changé (déploiement)" do
      get react_example_path, headers: { "X-Inertia" => "true", "X-Inertia-Version" => "ancienne-version" }

      expect(response).to have_http_status(:conflict)
      expect(response.headers["X-Inertia-Location"]).to end_with(react_example_path)
    end

    it "s'affiche dans la coquille de la nouvelle interface, avec son point d'entrée et sans Turbo Drive" do
      expect(user.new_interface).to be(false)

      get react_example_path

      html = Nokogiri::HTML(response.body)
      expect(html.at_css("body")["class"]).to include("ui-v2")
      expect(html.at_css("body")["data-turbo"]).to eq("false")
      expect(html.at_css("meta[name='turbo-visit-control']")["content"]).to eq("reload")
      expect(html.at_css("script[src*='inertia']")["data-turbo-track"]).to eq("reload")
      expect(html.at_css("script[data-page='app'][type='application/json']")).to be_present
      expect(html.at_css(".ui-app .ui-page #app")).to be_present
    end
  end

  it "reste fermé à un rôle sans accès (réservé aux Sourciers)" do
    sign_in User.create!(email: "kid@les4sources.be", password: "password123", access_roles: %w[kid])

    get react_example_path

    expect(response).to redirect_to(root_path)
    expect(flash[:alert]).to eq(AccessControl::NO_ACCESS)
  end

  it "laisse l'ancienne interface telle quelle : ni point d'entrée React, ni Turbo coupé" do
    sign_in user

    get root_path

    html = Nokogiri::HTML(response.body)
    expect(response).to have_http_status(:ok)
    expect(html.at_css("script[src*='inertia']")).to be_nil
    expect(html.at_css("meta[name='turbo-visit-control']")).to be_nil
    expect(html.at_css("body")["data-turbo"]).to be_nil
    expect(html.at_css("body")["class"].to_s).not_to include("ui-v2")
  end
end
