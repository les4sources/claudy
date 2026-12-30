require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

RSpec.describe Documents::InvoiceArchive do
  include FinanceBuilders

  let(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:year) { build_fiscal_year(entity, year: 2023) }
  let(:root) { DocumentFolder.create!(name: "Factures fournisseurs") }
  let(:dossier) { DocumentFolder.create!(name: "2023", parent: root) }

  before do
    build_general_account(code: "440000", name: "Fournisseurs")
    build_general_account(code: "612000", name: "Télécom", klass: 6, nature: "expense")
    ThirdParty.create!(name: "Arts Emoi ASBL", code: "ARTSEMOI", kind: "supplier")
    Accounting::ImportLedgerDocument.reset_cache!
  end

  after { Accounting::ImportLedgerDocument.reset_cache! }

  def piece(ref, libelle: "Accord du piano")
    Accounting::ImportLedgerDocument.new(
      legal_entity: entity, source_system: "winbooks", external_ref: "winbooks:#{ref}", journal: "purchases",
      entry_date: Date.new(2023, 3, 10), label: libelle,
      lines: [{ account_code: "440000", third_party_code: "ARTSEMOI", debit_cents: 0, credit_cents: 6_000 },
              { account_code: "612000", debit_cents: 6_000, credit_cents: 0 }]
    ).run!
    LedgerDocument.find_by!(external_ref: "winbooks:#{ref}")
  end

  def fichier(name, folder: dossier)
    DocumentFile.new(name: name, folder: folder).tap do |file|
      file.file.attach(io: StringIO.new("%PDF-1.4"), filename: name, content_type: "application/pdf")
      file.save!
    end
  end

  it "relie une facture à la pièce du même numéro et du même tiers, une photo par page comprise" do
    facture = piece("2023:ACHATS:65")
    pages = [fichier("65 - ArtsEmoi - 10-03-2023 (1).pdf"), fichier("65 - ArtsEmoi - 10-03-2023 (2).pdf")]

    result = described_class.new.call(apply: true)

    expect(result.linked.size).to eq(2)
    expect(pages.map { |file| file.reload.ledger_document }).to all(eq(facture))
    expect(described_class.new.call(apply: true)).to have_attributes(linked: [], already: 2, skipped: [])
  end

  it "n'écrit rien sans apply" do
    piece("2023:ACHATS:65")
    file = fichier("65 - ArtsEmoi - 10-03-2023.pdf")

    expect(described_class.new.call.linked.size).to eq(1)
    expect(file.reload.ledger_document).to be_nil
  end

  it "laisse ce qui n'a pas de numéro, pas de pièce, ou un autre tiers, et dit pourquoi" do
    piece("2023:ACHATS:65")
    fichier("65 - Voo - 10-03-2023.pdf")
    fichier("66 - ArtsEmoi.pdf")
    fichier("ArtsEmoi.pdf")

    result = described_class.new.call(apply: true)

    expect(result.linked).to be_empty
    expect(result.skipped).to contain_exactly(/65 - Voo.*« Arts Emoi ASBL/, /aucune pièce 66/, /pas de numéro/)
    expect(DocumentFile.where.not(ledger_document_id: nil)).to be_empty
  end

  it "cherche les notes de crédit dans leur propre journal" do
    piece("2023:ACHATS:1")
    note = piece("2023:NCACHA:1")
    file = fichier("1 - ArtsEmoi.pdf", folder: DocumentFolder.create!(name: "Notes de crédit", parent: dossier))

    described_class.new.call(apply: true)

    expect(file.reload.ledger_document).to eq(note)
  end
end
