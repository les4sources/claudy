require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Le grand livre : lire une écriture et changer le compte d'une ligne sans
# quitter l'écran (Michael, 2026-12-29).
RSpec.describe "Comptabilité > Grand livre", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders

  let(:user) { User.create!(email: "livre@les4sources.be", password: "password123") }
  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:year) { build_fiscal_year(entity) }
  let!(:banque) { build_general_account(code: "550000", name: "Banque") }
  let!(:attente) { build_general_account(code: "499000", name: "Attente", klass: 4) }
  let!(:buffets) { build_general_account(code: "601100", name: "Achats buffets", klass: 6, nature: "expense") }
  let!(:triodos) { build_cash_account(entity, banque, name: "Triodos") }
  let!(:ecriture) do
    entry = build_cash_entry(triodos, amount_cents: -4_500, label: "Interbio")
    allocate(entry, account: attente, amount_cents: -4_500, entity: entity)
    Accounting::PostCashEntry.new(cash_entry: entry).run!
  end
  let(:line) { JournalLine.find_by!(general_account: attente) }
  let(:url) { finance_ledger_path(general_account_id: attente.id, from: "2026-01-01", to: "2026-12-31") }

  before { sign_in user }

  def partiel(prop, **query)
    get "#{url}&#{query.to_query}", headers: { "X-Inertia" => "true", "X-Inertia-Version" => InertiaRails.configuration.version.to_s,
                                               "X-Inertia-Partial-Component" => "finance/ledger/index", "X-Inertia-Partial-Data" => prop }
    JSON.parse(response.body).fetch("props")[prop]
  end

  it "propose de changer le compte, sauf sur la trésorerie et un exercice clôturé" do
    get url
    expect_inertia.to render_component("finance/ledger/index")
    expect(inertia.props[:account]["lines"].sole).to include("changeUrl" => finance_journal_line_path(line), "entryId" => ecriture.id)
    expect(inertia.props[:targets].map { |t| t["label"] }).to contain_exactly("499000 Attente", "601100 Achats buffets")
    expect(inertia.props).not_to have_key(:entry)

    get finance_ledger_path(general_account_id: banque.id, from: "2026-01-01", to: "2026-12-31")
    expect(inertia.props[:account]["lines"].sole["changeUrl"]).to be_nil

    year.update_columns(status: "closed")
    get url
    expect(inertia.props[:account]["lines"].sole["changeUrl"]).to be_nil
  end

  it "donne l'écriture et l'éventuel refus à la demande" do
    fiche = partiel("entry", ecriture: ecriture.id)
    expect(fiche).to include("id" => ecriture.id, "reference" => "Banque 2026/1", "url" => finance_journal_entry_path(ecriture))
    expect(fiche["lines"].map { |l| l["accountCode"] }).to contain_exactly("550000", "499000")

    expect(partiel("refusal", ligne: line.id)).to eq("reason" => nil, "origin" => nil)
    MonthClosing.create!(period_month: Date.new(2026, 6, 1), closed_at: Time.current)
    expect(partiel("refusal", ligne: line.id)).to include("reason" => a_string_including("arrêté"), "origin" => finance_cash_entry_path(ecriture.source))
  end

  it "change le compte et revient au même grand livre" do
    patch finance_journal_line_path(line), params: { general_account_id: buffets.id }, headers: { "Referer" => "http://www.example.com#{url}" }

    expect(response).to redirect_to("http://www.example.com#{url}")
    expect(flash[:notice]).to eq("Ligne passée au 601100 Achats buffets.")
    expect(line.reload.general_account).to eq(buffets)
    get url
    expect(inertia.props[:account]).to include("lines" => [], "closingCents" => 0)
  end

  it "dit le refus dans la fenêtre, sans rien changer" do
    patch finance_journal_line_path(line), params: { general_account_id: banque.id }
    follow_redirect!

    expect(inertia.props[:errors].values.sole).to include("trésorerie")
    expect(line.reload.general_account).to eq(attente)
  end

  it "reste fermé à qui n'a pas la Comptabilité" do
    user.update!(access_roles: ["kid"])
    patch finance_journal_line_path(line), params: { general_account_id: buffets.id }

    expect(line.reload.general_account).to eq(attente)
  end
end
