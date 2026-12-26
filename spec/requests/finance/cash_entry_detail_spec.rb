require "rails_helper"
require Rails.root.join("spec/support/finance_builders")
require Rails.root.join("spec/support/queue_helpers")

# Epic #288, phase 5 — le détail d'une ligne s'ouvre en fenêtre depuis la file
# « À affecter », sans la quitter : la file porte déjà tout ce qu'elle montre. La page pleine reste l'URL qu'on partage.
RSpec.describe "Comptabilité — détail d'une ligne en fenêtre", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders
  include QueueHelpers

  let(:user) { User.create!(email: "compta@les4sources.be", password: "password123") }
  let(:entity) { build_legal_entity }
  let!(:fiscal_year) { build_fiscal_year(entity) }
  let!(:revenue) { build_general_account(code: "700000", name: "Hébergement", klass: 7, nature: "revenue") }
  let!(:bank) { build_cash_account(entity, build_general_account(code: "550000", name: "Banque")) }
  let!(:team) { Team.create!(name: "Pôle Accueil", kind: "economic") }
  let!(:entry) do
    build_cash_entry(bank, amount_cents: 30_000, label: "Virement séjour").tap do |e|
      e.update!(communication: "Séjour Dupont acompte\nsolde à l'arrivée", counterparty_name: "Hélène Dupont",
                counterparty_iban: "BE68539007547034", value_date: Date.new(2026, 6, 16),
                transaction_code: "00150000", statement_ref: "2026/117")
    end
  end

  before { sign_in user }

  def detail
    get finance_unallocated_cash_entries_path
    ligne_de_file(entry)["detail"]
  end

  it "montre les champs que la file tait : date de valeur, code opération, IBAN, relevé" do
    expect(detail).to include("valueDate" => "16 juin 2026", "transactionCode" => "00150000", "iban" => "BE68539007547034",
                              "statementRef" => "2026/117", "account" => "Banque Triodos", "counterparty" => "Hélène Dupont")
    expect(detail["communication"]).to include("solde à l'arrivée")
  end

  it "liste les affectations posées et le reste, sur une ligne à moitié affectée" do
    allocate(entry, account: revenue, amount_cents: 12_000, entity: entity, team: team)

    expect(detail["allocations"].sole).to include("account" => "700000 Hébergement", "team" => "Pôle Accueil",
                                                  "entity" => entity.name, "amountCents" => 12_000)
    expect(ligne_de_file(entry)["remainingCents"]).to eq(18_000)
  end

  it "porte un lien vers la page pleine de la ligne" do
    get finance_unallocated_cash_entries_path

    expect(ligne_de_file(entry)["url"]).to eq(finance_cash_entry_path(entry))
  end

  it "ouvre la page pleine avec de quoi affecter le reste ou exclure la ligne" do
    get finance_cash_entry_path(entry)

    expect_inertia.to render_component("finance/cash_entries/show")
    expect(inertia.props[:entry]).to include("open" => true, "remainingCents" => 30_000)
    expect(inertia.props[:form]).to be_present
    expect(inertia.props[:urls]["exclude"]).to eq(exclude_finance_cash_entry_path(entry))
  end
end
