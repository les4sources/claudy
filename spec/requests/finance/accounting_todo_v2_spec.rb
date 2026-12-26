require "rails_helper"

# Comptabilité, nouvelle interface (Michael, 2026-11-12) : la page des
# comptables s'ouvre sur « À faire ». La situation de chaque structure est
# partie dans la Situation financière.
RSpec.describe "Comptabilité — À faire", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { User.create!(email: "compta-todo@les4sources.be", password: "password123", new_interface: true, access_roles: %w[administratif]) }

  around { |example| travel_to(Time.zone.local(2026, 10, 30, 10)) { example.run } }
  before { sign_in user }

  def page = Nokogiri::HTML(response.body)

  it "montre les files, les échéances, la caisse et les repères, sans la situation des structures" do
    get finance_accounting_path

    expect(response).to have_http_status(:ok)
    expect_inertia.to render_component("finance/accounting/index")
    expect(inertia.props[:todo].map { |item| item["label"] }).to include("Classer les mails reçus")
    expect(inertia.props[:deadlines]).to eq([])
    expect(inertia.props[:cash]).to include("cents" => nil, "stale" => true, "url" => new_finance_cash_count_path)
    expect(inertia.props[:cash]["note"]).to include("Jamais comptée")
    expect(inertia.props[:references].map { |reference| reference["label"] }).to include("Plan comptable", "Grand livre")
    expect(inertia.props[:guide]).to be_present
  end

  it "montre les échéances légales des 30 jours, le retard compris" do
    srl = LegalEntity.create!(name: "SRL de test", form: "srl")
    ComplianceObligation.create!(title: "Déclaration TVA", legal_entity: srl, frequency: "yearly", first_due_on: Date.new(2026, 10, 25))
    ComplianceObligation.create!(title: "Bilan", legal_entity: srl, frequency: "yearly", first_due_on: Date.new(2027, 1, 31))
    ComplianceDeadlines::Generate.new.run!

    get finance_accounting_path

    expect(inertia.props[:deadlines].sole).to include("late" => true, "date" => "25 octobre 2026")
  end

  it "ne propose pas la Situation financière à l'Administratif seul" do
    get finance_accounting_path

    labels = page.css("a").map { |a| a.text.squish }
    expect(labels).to include("Comptabilité")
    expect(labels).not_to include("Situation financière")
  end
end
