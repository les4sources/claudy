require "rails_helper"

# Reporting › Site web (2026-10-03).
RSpec.describe "Reporting — statistiques du site", type: :request do
  include Devise::Test::IntegrationHelpers

  it "demande une connexion" do
    get site_stats_path

    expect(response).to redirect_to(new_user_session_path)
  end

  it "affiche le tableau de bord à un membre connecté, avec les pages vues" do
    sign_in User.create!(email: "stats@les4sources.be", password: "password123")
    SiteHit.create!(kind: "pageview", path: "/sejours/tarifs", visitor_hash: "v1", source: "Google",
                    occurred_at: Time.current, day: Time.zone.today, device: "Mobile")

    get site_stats_path(period: "7")

    expect(response).to have_http_status(:ok)
    expect_inertia.to render_component("site_stats/show")
    expect(inertia.props[:figures]["visits"]).to eq("value" => 1.0, "change" => nil)
    expect(inertia.props[:days].size).to eq(7)
    rankings = inertia.props[:rankings]
    expect(rankings["topPages"]).to eq([{ "label" => "/sejours/tarifs", "visits" => 1, "pageviews" => 1 }])
    expect(rankings["sources"]).to eq([{ "label" => "Google", "visits" => 1 }])
    expect(rankings["funnel"].first).to eq("label" => "Visites du site", "count" => 1, "share" => 100.0)
  end

  it "affiche un état vide lisible" do
    sign_in User.create!(email: "stats-vide@les4sources.be", password: "password123")

    get site_stats_path

    expect(response).to have_http_status(:ok)
    expect(inertia.props[:days].sum { |day| day["pageviews"] }).to eq(0)
    expect(inertia.props[:rankings]["funnel"].last).to include("count" => 0, "share" => nil)
  end
end
