require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

RSpec.describe Accounting::EntryOrigin do
  include FinanceBuilders

  # Toute classe qui passe une écriture doit savoir se dire en français.
  it "nomme toutes les pièces d'origine" do
    described_class::KIND_LABELS.each_key { |name| expect(name.safe_constantize).to be < ApplicationRecord }
  end

  it "nomme l'exercice d'une écriture de clôture et y mène" do
    entity = build_legal_entity
    year = build_fiscal_year(entity)
    entry = post_simple_entry(entity: entity, source: year, debit_account: build_general_account(code: "550000"),
                              credit_account: build_general_account(code: "140000", klass: 1, nature: "liability"))

    origin = described_class.new(entry)
    expect(origin.label).to eq("Clôture d'exercice · 2026")
    expect(origin.path).to eq("/finance/fiscal_years")
  end

  it "le dit quand la pièce a été supprimée, ou quand il n'y en a pas" do
    entity = build_legal_entity
    year = build_fiscal_year(entity)
    comptes = { debit_account: build_general_account(code: "550000"), credit_account: build_general_account(code: "551000") }
    libre = post_simple_entry(entity: entity, **comptes)
    orpheline = post_simple_entry(entity: entity, source: year, **comptes)
    orpheline.update_columns(source_type: "PurchaseInvoice", source_id: 0)

    expect(described_class.new(libre).label).to eq("Aucune pièce liée")
    expect(described_class.new(JournalEntry.find(orpheline.id))).to have_attributes(label: "Facture d'achat (supprimée depuis)", path: nil)
  end
end
