require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Comptabilité › Livres › Journaux et la fiche d'une écriture (Michael,
# 2026-12-22).
RSpec.describe "Comptabilité > Journaux", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { User.create!(email: "journaux@les4sources.be", password: "password123") }
  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:year) { build_fiscal_year(entity) }
  let!(:banque) { build_general_account(code: "550000", name: "Banque") }
  let!(:energie) { build_general_account(code: "612000", name: "Énergie", klass: 6, nature: "expense") }
  let!(:triodos) { build_cash_account(entity, banque, name: "Triodos") }
  let!(:ligne) do
    build_cash_entry(triodos, amount_cents: -4_500, label: "Luminus").tap do |entry|
      allocate(entry, account: energie, amount_cents: -4_500, entity: entity)
      Accounting::PostCashEntry.new(cash_entry: entry, whodunnit: "lily@les4sources.be").run!
    end
  end
  let(:ecriture) { ligne.reload.journal_entry }

  before do
    travel_to Time.zone.parse("2026-12-22 10:00")
    sign_in user
  end

  it "liste les journaux de l'exercice en cours" do
    get finance_journals_path

    expect_inertia.to render_component("finance/journals/index")
    expect(inertia.props[:journals].sole).to include("label" => "Banque · Triodos", "count" => 1, "totalCents" => 4_500)
    expect(inertia.props[:missing]).to eq([])
    expect(inertia.props[:guide]["terms"].map { |t| t["word"] }).to include("Journal")
  end

  it "ouvre un journal, ses lignes et ses mois" do
    get finance_journal_path("bank-#{triodos.id}", fiscal_year_id: year.id, mois: "2026-06")

    expect_inertia.to render_component("finance/journals/show")
    expect(inertia.props[:months].map { |m| [m["label"], m["count"], m["current"]] }).to eq([["Toute l'année", 1, false], ["Juin", 1, true]])
    entry = inertia.props[:entries].sole
    expect(entry).to include("reference" => "Banque 2026/1", "dateLabel" => "15 juin 2026")
    expect(entry["lines"].map { |l| [l["accountCode"], l["debitCents"], l["creditCents"]] }).to contain_exactly(["550000", 0, 4_500], ["612000", 4_500, 0])
    expect(inertia.props[:totalCents]).to eq(4_500)

    get finance_journal_path("bank-#{triodos.id}", fiscal_year_id: year.id, q: "boulangerie")
    expect(inertia.props[:entries]).to eq([])
  end

  it "ramène à la liste quand le journal n'existe pas cette année-là" do
    get finance_journal_path("sales", fiscal_year_id: year.id)

    expect(response).to redirect_to(finance_journals_path(fiscal_year_id: year.id))
  end

  it "montre la fiche d'une écriture et la pièce d'où elle vient" do
    get finance_journal_entry_path(ecriture)

    expect_inertia.to render_component("finance/journal_entries/show")
    entry = inertia.props[:entry]
    expect(entry).to include("journal" => "Banque · Triodos", "author" => "lily@les4sources.be", "totalCents" => 4_500, "reversal" => nil)
    expect(entry["origin"]).to eq("label" => "Ligne de trésorerie · Triodos", "url" => finance_cash_entry_path(ligne))
  end

  # Michael, 2026-12-30 : les factures du Drive, copiées dans Documents.
  describe "la facture d'avant Claudy" do
    let(:fournisseurs) { build_general_account(code: "440000", name: "Fournisseurs") }
    let(:reprise) do
      piece = LedgerDocument.create!(source_system: "winbooks", external_ref: "winbooks:2026:ACHATS:82", document_date: Date.new(2026, 1, 12), label: "Voo")
      Accounting::PostDocument.new(
        legal_entity: entity, journal: "purchases", entry_date: piece.document_date, label: "Voo", source: piece, whodunnit: "reprise",
        lines: [{ account: fournisseurs, debit_cents: 0, credit_cents: 6_776 }, { account: energie, debit_cents: 6_776, credit_cents: 0 }]
      ).run!
    end
    let(:dossier) { DocumentFolder.create!(name: "Factures fournisseurs") }
    let!(:facture) do
      DocumentFile.new(name: "82 - Voo.pdf", folder: dossier, ledger_document: reprise.source).tap do |file|
        file.file.attach(io: StringIO.new("%PDF-1.4"), filename: "82 - Voo.pdf", content_type: "application/pdf")
        file.save!
      end
    end

    it "s'affiche avec son écriture, et la page du document y mène" do
      get finance_journal_entry_path(reprise)
      expect(inertia.props[:entry]["documents"].sole).to include(
        "name" => "82 - Voo.pdf", "viewer" => "pdf", "url" => documents_file_path(facture),
        "rawUrl" => raw_documents_file_path(facture, filename: "82 - Voo.pdf")
      )

      get documents_file_path(facture)
      expect(inertia.props[:facts]["entry"]).to eq("label" => reprise.reference, "url" => finance_journal_entry_path(reprise))
    end

    it "disparaît de l'écriture une fois à la corbeille" do
      facture.update!(deleted_at: Time.current)

      get finance_journal_entry_path(reprise)
      expect(inertia.props[:entry]["documents"]).to eq([])
    end

    it "se retrouve depuis la liste des achats" do
      get finance_purchase_invoices_path
      expect(inertia.props[:urls]["archive"]).to eq(documents_folder_path(dossier))

      get finance_sales_invoices_path
      expect(inertia.props[:urls]["archive"]).to be_nil
    end

    it "ne montre pas l'écriture à qui n'ouvre pas la Comptabilité" do
      user.update!(access_roles: %w[sourcier])

      get documents_file_path(facture)
      expect(inertia.props[:facts]["entry"]).to be_nil
    end
  end

  it "relie une écriture à sa contre-passation, dans les deux sens" do
    original = ecriture
    Accounting::UnpostCashEntry.new(cash_entry: ligne).run!
    miroir = JournalEntry.find_by!(reversal_of_id: original.id)

    get finance_journal_entry_path(original)
    expect(inertia.props[:entry]["reversal"]["url"]).to eq(finance_journal_entry_path(miroir))
    expect(inertia.props[:entry]["origin"]).to eq("label" => "Passation annulée", "url" => nil)

    get finance_journal_entry_path(miroir)
    expect(inertia.props[:entry]["reversalOf"]["url"]).to eq(finance_journal_entry_path(original))
    expect(inertia.props[:entry]["origin"]["label"]).to eq("Contre-passation")
  end

  it "mène à la fiche depuis le grand livre et la ligne de trésorerie" do
    get finance_ledger_path(general_account_id: energie.id)
    expect(inertia.props[:account]["lines"].map { |line| line["url"] }).to include(finance_journal_entry_path(ecriture))

    get finance_cash_entry_path(ligne)
    expect(response.body).to include(finance_journal_entry_path(ecriture))
  end

  it "reste fermé à qui n'a pas le rôle Administratif" do
    user.update!(access_roles: %w[sourcier])

    get finance_journals_path
    expect(response).to redirect_to(root_path)
    get finance_journal_entry_path(ecriture)
    expect(response).to redirect_to(root_path)
  end
end
