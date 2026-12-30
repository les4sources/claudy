require "rails_helper"

RSpec.describe Plausible::PageVisits do
  let(:endpoint) { "https://stats.semisto.org/api/v2/query" }

  around do |example|
    previous = ENV["PLAUSIBLE_API_KEY"]
    ENV["PLAUSIBLE_API_KEY"] = "cle-de-test"
    example.run
    ENV["PLAUSIBLE_API_KEY"] = previous
  end

  def answer(matching, *rows)
    results = rows.map { |metrics, dimension| { metrics: metrics, dimensions: [dimension].compact } }
    stub_request(:post, endpoint).with(body: hash_including(matching), headers: { "Authorization" => "Bearer cle-de-test" })
                                 .to_return(status: 200, body: { results: results }.to_json)
  end

  it "donne les visiteurs de chaque page, zéro pour une page jamais vue" do
    answer({ filters: [["is", "event:page", %w[/evenements/a /evenements/b]]], date_range: "all" }, [[42], "/evenements/a"])

    expect(described_class.new.totals(%w[/evenements/b /evenements/a])).to eq("/evenements/a" => 42, "/evenements/b" => 0)
  end

  it "ne demande rien sans page" do
    expect(described_class.new.totals([])).to eq({})
  end

  it "détaille une page : visiteurs, vues, 30 derniers jours et sources" do
    answer({ date_range: "all", metrics: %w[visitors pageviews] }, [[42, 60]])
    answer({ date_range: "30d" }, [[7, 9]])
    answer({ dimensions: %w[visit:source] }, [[30], "Facebook"], [[12], "Direct / None"])

    expect(described_class.new.detail("/evenements/a")).to eq(
      visitors: 42, pageviews: 60, recent: 7,
      sources: [{ label: "Facebook", visitors: 30 }, { label: "Accès direct", visitors: 12 }]
    )
  end

  it "dit ce qui ne va pas : clé absente, clé refusée, panne" do
    stub_request(:post, endpoint).to_return(status: 401)
    expect { described_class.new.detail("/a") }.to raise_error(Plausible::Client::Error, /refuse la clé/)

    stub_request(:post, endpoint).to_timeout
    expect { described_class.new.detail("/a") }.to raise_error(Plausible::Client::Error, /ne répond pas/)

    ENV["PLAUSIBLE_API_KEY"] = nil
    expect { described_class.new.detail("/a") }.to raise_error(Plausible::Client::Error, /pas encore branché/)
  end
end
