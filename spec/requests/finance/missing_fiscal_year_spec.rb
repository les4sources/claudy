require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Sentry CLAUDY-8C (2026-12-25) : affecter depuis la file une ligne d'une année
# sans exercice (la SRL en 2025) répondait en 500. L'écran dit maintenant quel
# exercice manque.
RSpec.describe "À affecter > aucun exercice ne couvre la ligne", type: :request do
  include FinanceBuilders

  let(:user) { User.create!(email: "compta-exercice@les4sources.be", password: "password123") }
  let!(:entity) { build_legal_entity }
  let!(:fiscal_year) { build_fiscal_year(entity) }
  let!(:banque) { build_cash_account(entity, build_general_account(code: "550000", name: "Banque")) }
  let!(:frais) { build_general_account(code: "618000", name: "Frais bancaires", klass: 6, nature: "expense") }
  let!(:entry) { build_cash_entry(banque, amount_cents: -150, entry_date: Date.new(2025, 12, 2), label: "Frais carte") }
  let(:depuis_la_file) do
    { "Accept" => "text/vnd.turbo-stream.html",
      "Referer" => "http://www.example.com#{finance_unallocated_cash_entries_path}" }
  end

  before { sign_in user }

  it "accepte la suggestion et explique, dans la ligne, pourquoi elle n'est pas comptabilisée" do
    suggestion = AllocationSuggestion.create!(cash_entry: entry, general_account: frais, legal_entity: entity,
                                              amount_cents: -150, confidence: 90, rationale: "Règle « Frais bancaires »")

    patch finance_allocation_suggestion_path(suggestion, decision: "accept"), headers: depuis_la_file

    expect(response).to have_http_status(:ok)
    expect(response.body).to include(%(target="file-ligne-#{entry.id}"), "Affectation enregistrée, mais", "Aucun exercice ouvert")
    expect(suggestion.reload.status).to eq("accepted")
    expect(entry.reload).to be_fully_allocated
    expect(entry).not_to be_posted
  end

  it "refuse de payer une facture depuis cette ligne, sans rien écrire" do
    build_general_account(code: "440000", name: "Fournisseurs", klass: 4, nature: "liability")
    fournisseur = ThirdParty.create!(name: "Antargaz", kind: "supplier")
    facture = PurchaseInvoice.create!(legal_entity: entity, third_party: fournisseur, number: "F-1",
                                      issued_on: Date.new(2026, 6, 1), total_cents: 150)
    facture.purchase_invoice_lines.create!(general_account: frais, amount_cents: 150)
    PurchaseInvoices::Advance.new(purchase_invoice: facture).submit!

    expect { post pay_invoice_finance_cash_entry_path(entry, purchase_invoice_id: facture.id), headers: depuis_la_file }
      .not_to change(CashAllocation, :count)

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Aucun exercice ouvert")
    expect(facture.reload).to be_to_pay
  end
end
