require "rails_helper"
require Rails.root.join("spec/support/finance_builders")
require Rails.root.join("spec/support/queue_helpers")
require Rails.root.join("spec/support/mail_intake_helpers")

# La proposition de Jev arrive ligne par ligne, à la volée : l'écran « À
# affecter » ne l'attend jamais, et une ligne ne se redemande pas.
RSpec.describe "Finances > Trésorerie > propositions de Jev", type: :request do
  include FinanceBuilders
  include QueueHelpers

  let(:user) { User.create!(email: "compta@les4sources.be", password: "password123") }
  let(:entity) { build_legal_entity }
  let!(:fiscal_year) { build_fiscal_year(entity) }
  let!(:bank_account) { build_general_account(code: "550000", name: "Banque") }
  let!(:bar) { build_general_account(code: "701001", name: "Bar", klass: 7, nature: "revenue") }
  let!(:cash_account) { build_cash_account(entity, bank_account) }
  let!(:entry) do
    build_cash_entry(cash_account, amount_cents: 450, label: "Payconiq").tap do |e|
      e.update!(counterparty_name: "DUPONT MARIE", communication: "consos")
    end
  end
  let(:jev) { MailIntakeHelpers::FakeJev.new { |_id, _q| { "choice" => bar.to_s, "confidence" => 0.93 } } }

  before do
    sign_in user
    Finance::AllocationHistory.reset!
    precedent = build_cash_entry(cash_account, amount_cents: 350, entry_date: Date.new(2026, 5, 2), label: "Payconiq")
    precedent.update!(counterparty_name: "DUPONT MARIE", communication: "consos bar")
    allocate(precedent, account: bar, amount_cents: 350, entity: entity)
    Accounting::PostCashEntry.new(cash_entry: precedent).run!
  end

  it "fait demander Jev à l'ouverture d'une ligne sans règle, quand il est configuré" do
    allow(Jev::Client).to receive(:api_key).and_return("cle-de-test")

    get finance_unallocated_cash_entries_path

    expect(ligne_de_file(entry)["suggestionUrl"]).to eq(suggestion_finance_cash_entry_path(entry))
  end

  it "ne demande rien sans clé TypeSafe" do
    allow(Jev::Client).to receive(:api_key).and_return(nil)

    get finance_unallocated_cash_entries_path

    expect(ligne_de_file(entry)["suggestionUrl"]).to be_nil
  end

  it "rend la proposition de Jev pour la ligne" do
    allow(Jev::Client).to receive(:new).and_return(jev)

    get suggestion_finance_cash_entry_path(entry)

    expect(entry.reload.allocation_suggestions.pending.first.source).to eq("jev")
    expect(response.parsed_body["suggestion"]).to include("account" => "701001 Bar", "source" => "Jev", "confidence" => 93, "amountCents" => 450)
  end

  it "ne rend rien quand Jev n'est pas assez sûr, puis ne le repose plus" do
    allow(Jev::Client).to receive(:new).and_return(
      MailIntakeHelpers::FakeJev.new { |_id, _q| { "choice" => bar.to_s, "confidence" => 0.55 } }
    )

    get suggestion_finance_cash_entry_path(entry)
    expect(response.parsed_body).to eq("suggestion" => nil)

    allow(Jev::Client).to receive(:api_key).and_return("cle-de-test")
    get finance_unallocated_cash_entries_path
    expect(ligne_de_file(entry)["suggestionUrl"]).to be_nil
  end
end
