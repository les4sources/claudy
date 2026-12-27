require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Epic #240, phase 2 — les écrans Comptabilité > Achats.
RSpec.describe "Comptabilité > Achats", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { User.create!(email: "compta@les4sources.be", password: "password123") }
  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:fiscal_year) { build_fiscal_year(entity) }
  let!(:charges) { build_general_account(code: "612000", name: "Énergie", klass: 6, nature: "expense") }
  let!(:fournisseurs) { build_general_account(code: "440000", name: "Fournisseurs", klass: 4, nature: "liability") }
  let!(:antargaz) { ThirdParty.create!(name: "Antargaz", kind: "supplier", vat_number: "BE0123456789") }
  let!(:luminus) { ThirdParty.create!(name: "Luminus", kind: "supplier") }
  let!(:technique) { Team.create!(name: "Pôle Technique", kind: "economic") }

  before { sign_in user }

  def cree_facture(tiers: antargaz, total: 12_000, number: "F-2026-1", ventile: true, status: nil)
    facture = PurchaseInvoice.create!(legal_entity: entity, third_party: tiers, number: number,
                                      issued_on: Date.new(2026, 6, 1), total_cents: total)
    facture.purchase_invoice_lines.create!(general_account: charges, team: technique, amount_cents: total) if ventile
    facture.update_column(:status, status) if status
    facture.reload
  end

  def suppliers = inertia.props[:invoices].pluck("supplier")

  describe "GET /finance/purchases" do
    it "liste les factures avec leurs totaux par statut" do
      cree_facture
      cree_facture(tiers: luminus, total: 45_000, number: "L-9")

      get finance_purchase_invoices_path

      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("finance/purchase_invoices/index")
      expect(suppliers).to contain_exactly("Antargaz", "Luminus")
      expect(inertia.props[:totals].first).to include("label" => "À traiter", "count" => 2, "cents" => 57_000)
    end

    it "filtre par fournisseur" do
      cree_facture
      cree_facture(tiers: luminus, total: 45_000, number: "L-9")

      get finance_purchase_invoices_path(third_party_id: luminus.id)

      expect(suppliers).to eq(["Luminus"])
      # La boussole, elle, ne suit pas le filtre, et le garde dans ses liens.
      expect(inertia.props[:totals].first).to include("count" => 2, "url" => finance_purchase_invoices_path(third_party_id: luminus.id, status: "to_process"))
    end

    it "filtre par pôle" do
      cree_facture
      autre = Team.create!(name: "Pôle Accueil", kind: "economic")

      get finance_purchase_invoices_path(team_id: autre.id)

      expect(suppliers).to be_empty
    end

    it "filtre par période" do
      cree_facture

      get finance_purchase_invoices_path(from: "2026-07-01")

      expect(suppliers).to be_empty
    end

    it "trie par échéance, la plus pressante d'abord, et signale les échues" do
      travel_to Date.new(2026, 10, 29) do
        echue = cree_facture(number: "ECHUE")
        echue.update_column(:due_on, Date.new(2026, 10, 1))
        proche = cree_facture(tiers: luminus, number: "PROCHE")
        proche.update_column(:due_on, Date.new(2026, 11, 3))
        payee = cree_facture(number: "PAYEE", status: "paid")
        payee.update_column(:due_on, Date.new(2026, 9, 1))
        cree_facture(number: "SANS")

        get finance_purchase_invoices_path(sort: "due_on")

        rows = inertia.props[:invoices]
        expect(rows.pluck("number")).to eq(%w[PAYEE ECHUE PROCHE SANS])
        expect(inertia.props[:overdue]).to include("count" => 1)
        expect(rows.map { |row| row["due"]&.slice("hint", "late", "soon") }).to eq(
          [{ "hint" => nil, "late" => false, "soon" => false }, { "hint" => "en retard de 28 j", "late" => true, "soon" => false },
           { "hint" => "dans 5 j", "late" => false, "soon" => true }, nil]
        )
      end
    end

    it "garde le tri par date par défaut et propose le tri par échéance" do
      travel_to Date.new(2026, 10, 29) do
        cree_facture.update_column(:due_on, Date.new(2026, 10, 1))

        get finance_purchase_invoices_path(status: "to_process")

        expect(inertia.props[:sort]).to eq("issued_on")
        expect(inertia.props[:overdue]).to include("count" => 1)
      end
    end

    it "ne tombe pas sur une date illisible" do
      cree_facture

      get finance_purchase_invoices_path(from: "hier")

      expect(response).to have_http_status(:ok)
      expect(suppliers).to eq(["Antargaz"])
    end
  end

  describe "GET /finance/purchases/new" do
    it "propose les choix de la saisie et la création d'un fournisseur" do
      get new_finance_purchase_invoice_path

      expect_inertia.to render_component("finance/purchase_invoices/new")
      expect(inertia.props[:quickSupplierUrl]).to eq(quick_finance_third_parties_path)
      expect(inertia.props[:choices]["suppliers"].pluck("label")).to eq(%w[Antargaz Luminus])
      expect(inertia.props[:choices]["vatRates"].pluck("value")).to eq(%w[21 12 6 0])
      expect(inertia.props[:invoice]).to include("id" => nil, "kind" => "invoice", "legalEntityId" => entity.id.to_s, "totalCents" => nil, "lines" => [])
    end
  end

  describe "POST /finance/purchases" do
    it "enregistre une facture et sa ventilation" do
      expect {
        post finance_purchase_invoices_path,
             params: { purchase_invoice: {
               legal_entity_id: entity.id, third_party_id: antargaz.id, number: "F-2026-9",
               issued_on: "2026-06-01", total_euros: "120,00",
               purchase_invoice_lines_attributes: {
                 "0" => { general_account_id: charges.id, team_id: technique.id,
                          amount_euros: "80,00", label: "Gaz" },
                 "1" => { general_account_id: charges.id, amount_euros: "40,00", label: "Location citerne" }
               }
             } }
      }.to change { PurchaseInvoice.count }.by(1)

      facture = PurchaseInvoice.last
      expect(facture.total_cents).to eq(12_000)
      expect(facture.purchase_invoice_lines.sum(&:amount_cents)).to eq(12_000)
      expect(facture.status).to eq("to_process")
    end

    it "ajoute la TVA aux lignes tapées HTVA pour couvrir le total TVAC" do
      post finance_purchase_invoices_path,
           params: { purchase_invoice: {
             legal_entity_id: entity.id, third_party_id: antargaz.id, number: "2026-014",
             issued_on: "2026-10-15", total_euros: "1438,82",
             purchase_invoice_lines_attributes: {
               "0" => { general_account_id: charges.id, net_euros: "1189,11", vat_rate: "21", label: "Pains" }
             }
           } }

      facture = PurchaseInvoice.last
      expect(facture.purchase_invoice_lines.first.vat_cents).to eq(24_971)
      expect(facture).to be_balanced
    end

    it "prend les montants tapés TVA comprise quand la ventilation est en TVAC" do
      post finance_purchase_invoices_path,
           params: { purchase_invoice: {
             legal_entity_id: entity.id, third_party_id: antargaz.id, number: "20113915",
             issued_on: "2026-10-28", total_euros: "349,09", amounts_include_vat: "true",
             purchase_invoice_lines_attributes: {
               "0" => { general_account_id: charges.id, entered_euros: "127,78", vat_rate: "6", label: "reBEL sel de mer" },
               "1" => { general_account_id: charges.id, entered_euros: "160,51", vat_rate: "6", label: "Bionina" },
               "2" => { general_account_id: charges.id, entered_euros: "60,80", vat_rate: "21", label: "Vinaigre ménager" }
             }
           } }

      facture = PurchaseInvoice.last
      expect(facture.purchase_invoice_lines.map(&:amount_cents)).to eq([12_778, 16_051, 6_080])
      # 288,29 € à 6 % : 16,32 € de TVA ; 60,80 € à 21 % : 10,55 €.
      expect(facture.lines_vat_cents).to eq(1_632 + 1_055)
      expect(facture).to be_balanced
    end

    it "tape la ventilation HTVA par défaut" do
      post finance_purchase_invoices_path,
           params: { purchase_invoice: {
             legal_entity_id: entity.id, third_party_id: antargaz.id, number: "2026-015",
             issued_on: "2026-10-15", total_euros: "121,00", amounts_include_vat: "false",
             purchase_invoice_lines_attributes: {
               "0" => { general_account_id: charges.id, entered_euros: "100", vat_rate: "21" }
             }
           } }

      expect(PurchaseInvoice.last.purchase_invoice_lines.first).to have_attributes(amount_cents: 12_100, vat_cents: 2_100)
    end

    # Les lignes déjà enregistrées reviennent HTVA, avec leur taux.
    it "rouvre une ligne au montant HTVA" do
      facture = cree_facture(ventile: false)
      facture.purchase_invoice_lines.create!(general_account: charges, amount_cents: 12_100, vat_cents: 2_100, vat_rate: 21)

      get edit_finance_purchase_invoice_path(facture)

      expect(inertia.props[:invoice]["lines"].sole).to include("amountCents" => 10_000, "vatRate" => "21", "accountId" => charges.id.to_s)
    end

    it "retire une ligne et en ajoute une autre, numérotées comme le formulaire les envoie" do
      facture = cree_facture
      ancienne = facture.purchase_invoice_lines.sole

      patch finance_purchase_invoice_path(facture), params: { purchase_invoice: { purchase_invoice_lines_attributes: {
        "0" => { general_account_id: charges.id, entered_euros: "120", vat_rate: "0" }, "1" => { id: ancienne.id, _destroy: "1" }
      } } }

      expect(facture.reload.purchase_invoice_lines.map(&:amount_cents)).to eq([12_000])
      expect(facture.purchase_invoice_lines.sole).not_to eq(ancienne)
    end

    it "garde le mail et la file d'où l'on vient quand le formulaire est refusé" do
      cree_facture

      post finance_purchase_invoices_path(from_inbox: 1, inbox_q: "gaz"),
           params: { purchase_invoice: {
             legal_entity_id: entity.id, third_party_id: antargaz.id, number: "F-2026-1",
             issued_on: "2026-10-28", total_euros: "127,78", amounts_include_vat: "true",
             purchase_invoice_lines_attributes: {
               "0" => { general_account_id: charges.id, entered_euros: "127,78", vat_rate: "6" }
             }
           } }

      expect(response).to redirect_to(new_finance_purchase_invoice_path(from_inbox: 1, inbox_q: "gaz", kind: "invoice"))
      follow_redirect!
      expect(inertia.props[:url]).to eq(finance_purchase_invoices_path(from_inbox: 1, inbox_q: "gaz"))
    end

    it "refuse un numéro déjà vu chez le même fournisseur, en montrant l'existante" do
      existante = cree_facture

      expect {
        post finance_purchase_invoices_path,
             params: { purchase_invoice: { legal_entity_id: entity.id, third_party_id: antargaz.id,
                                           number: "F-2026-1", issued_on: "2026-07-01",
                                           total_euros: "50,00" } }
      }.not_to change { PurchaseInvoice.count }

      follow_redirect!
      expect(inertia.props[:errors]).to eq("number" => "Ce numéro existe déjà pour ce tiers : facture ##{existante.id}.")
      expect(inertia.props[:existing]).to eq("label" => "Facture ##{existante.id}", "url" => finance_purchase_invoice_path(existante))
    end
  end

  describe "GET /finance/purchases/:id" do
    it "montre la ventilation, le garde des 5 000 € et l'absence d'écriture" do
      facture = cree_facture(total: 600_000)

      get finance_purchase_invoice_path(facture)

      expect(response).to have_http_status(:ok)
      expect_inertia.to render_component("finance/purchase_invoices/show")
      expect(inertia.props[:alerts]).to include("doubleSignatureCents" => 500_000)
      expect(inertia.props[:lines]).to include("cents" => 600_000, "missingCents" => 0)
      expect(inertia.props[:lines]["rows"].sole).to include("team" => "Pôle Technique")
      expect(inertia.props[:invoice]).to include("stage" => "to_process", "editable" => true)
      expect(inertia.props).to include(journalEntry: nil, balance: nil, unpost: nil)
    end

    it "signale un fournisseur sans numéro de TVA" do
      facture = cree_facture(tiers: luminus, number: "L-1")

      get finance_purchase_invoice_path(facture)

      expect(inertia.props[:alerts]["missingVat"]).to be(true)
    end

    it "retire l'alerte dès que le numéro de TVA du fournisseur est complété" do
      facture = cree_facture(tiers: luminus, number: "L-1")
      luminus.update!(vat_number: "BE0425528904")

      get finance_purchase_invoices_path

      expect(inertia.props[:invoices].sole).to include("number" => "L-1", "missingVat" => false)
      expect(facture.reload.quality_flags).not_to include("no_vat_number")
    end
  end

  describe "POST /finance/purchases/:id/submit" do
    it "comptabilise et redirige avec un message" do
      facture = cree_facture

      expect {
        post submit_finance_purchase_invoice_path(facture)
      }.to change { JournalEntry.count }.by(1)

      expect(facture.reload.status).to eq("to_pay")
      expect(flash[:notice]).to include("journal des achats")
      follow_redirect!
      expect(inertia.props[:journalEntry]["url"]).to eq(finance_journal_entry_path(JournalEntry.last))
    end

    it "refuse une facture mal ventilée sans rien écrire" do
      facture = cree_facture(ventile: false)

      expect {
        post submit_finance_purchase_invoice_path(facture)
      }.not_to change { JournalEntry.count }

      expect(flash[:alert]).to include("à ventiler")
    end
  end

  describe "la contestation" do
    it "exige un motif" do
      facture = cree_facture

      post dispute_finance_purchase_invoice_path(facture), params: { reason: "" }

      expect(facture.reload.status).to eq("to_process")
    end

    it "bloque la facture avec son motif, et la rouvre" do
      facture = cree_facture

      post dispute_finance_purchase_invoice_path(facture), params: { reason: "Livraison jamais reçue" }
      expect(facture.reload.status).to eq("disputed")

      post reopen_finance_purchase_invoice_path(facture)
      expect(facture.reload.status).to eq("to_process")
    end
  end

  # Michael, 2026-10-31 (facture #23) : un PDF déposé pour remplacer le XML
  # venu du mail n'arrivait jamais.
  describe "la pièce justificative" do
    it "remplace le XML joint par le PDF déposé" do
      facture = cree_facture
      facture.document.attach(io: StringIO.new("<Invoice/>"), filename: "facture.xml", content_type: "application/xml")
      facture.update!(pdf_sha256: Digest::SHA256.hexdigest("<Invoice/>"))
      pdf = fixture_file_upload("ticket.pdf", "application/pdf")

      patch finance_purchase_invoice_path(facture), params: { purchase_invoice: { notes: "PDF reçu", document: pdf } }

      expect(response).to redirect_to(finance_purchase_invoice_path(facture))
      facture.reload
      expect(facture.document.filename.to_s).to eq("ticket.pdf")
      expect(facture.document.content_type).to eq("application/pdf")
      expect(facture.pdf_sha256).to eq(Digest::SHA256.file(file_fixture("ticket.pdf")).hexdigest)
    end

    # Sans autre changement, `attach` sauve tout de suite et vide le fichier :
    # l'empreinte doit être prise avant.
    it "prend l'empreinte du PDF même quand rien d'autre ne change" do
      facture = cree_facture

      patch finance_purchase_invoice_path(facture),
            params: { purchase_invoice: { document: fixture_file_upload("ticket.pdf", "application/pdf") } }

      expect(facture.reload.pdf_sha256).to eq(Digest::SHA256.file(file_fixture("ticket.pdf")).hexdigest)
    end
  end

  # Michael, 2026-10-31 : la facture #23 était déjà « À payer », donc sans
  # bouton « Modifier », et sa pièce restait le XML du mail.
  describe "POST /finance/purchases/:id/replace_document" do
    def joint_un_xml(facture)
      facture.document.attach(io: StringIO.new("<Invoice/>"), filename: "facture.xml", content_type: "application/xml")
      facture.update!(pdf_sha256: Digest::SHA256.hexdigest("<Invoice/>"))
    end

    it "remplace la pièce d'une facture comptabilisée sans toucher à l'écriture" do
      facture = cree_facture
      post submit_finance_purchase_invoice_path(facture)
      joint_un_xml(facture.reload)
      expect(facture.status).to eq("to_pay")
      ecriture = JournalEntry.find_by!(source: facture, journal: "purchases")

      get finance_purchase_invoice_path(facture)
      expect(inertia.props[:document]).to include("format" => "XML", "viewer" => nil)
      expect(inertia.props[:urls]["replaceDocument"]).to eq(replace_document_finance_purchase_invoice_path(facture))

      post replace_document_finance_purchase_invoice_path(facture),
           params: { purchase_invoice: { document: fixture_file_upload("ticket.pdf", "application/pdf") } }

      expect(response).to redirect_to(finance_purchase_invoice_path(facture))
      expect(flash[:notice]).to eq("Pièce remplacée.")
      facture.reload
      expect(facture.document.filename.to_s).to eq("ticket.pdf")
      expect(facture.status).to eq("to_pay")
      expect(facture.pdf_sha256).to eq(Digest::SHA256.file(file_fixture("ticket.pdf")).hexdigest)
      expect(JournalEntry.where(source: facture)).to contain_exactly(ecriture)
    end

    it "refuse une pièce déjà déposée sur une autre facture" do
      autre = cree_facture(number: "F-AUTRE")
      autre.update!(pdf_sha256: Digest::SHA256.file(file_fixture("ticket.pdf")).hexdigest)
      facture = cree_facture
      joint_un_xml(facture)

      post replace_document_finance_purchase_invoice_path(facture),
           params: { purchase_invoice: { document: fixture_file_upload("ticket.pdf", "application/pdf") } }

      expect(flash[:alert]).to include("déjà été déposée")
      expect(facture.reload.document.filename.to_s).to eq("facture.xml")
      follow_redirect!
      expect(inertia.props[:existing]["url"]).to eq(finance_purchase_invoice_path(autre))
    end

    it "demande un fichier" do
      facture = cree_facture

      post replace_document_finance_purchase_invoice_path(facture), params: { purchase_invoice: { document: "" } }

      expect(flash[:alert]).to eq("Choisis d'abord le fichier de la pièce.")
    end
  end

  describe "une facture comptabilisée" do
    it "ne se modifie plus" do
      facture = cree_facture
      post submit_finance_purchase_invoice_path(facture)

      get edit_finance_purchase_invoice_path(facture)

      expect(response).to redirect_to(finance_purchase_invoice_path(facture))
      expect(flash[:alert]).to include("contre-passation")
    end
  end

  # Payée en magasin par un membre (Michael, 2026-10-22) : sa note de frais la
  # rembourse et porte la charge.
  describe "POST /finance/purchases/:id/paid_by_member" do
    let!(:marie) { Human.create!(name: "Marie Test") }

    it "propose le geste sur une facture à traiter" do
      facture = cree_facture

      get finance_purchase_invoice_path(facture)

      expect(inertia.props[:member]["humans"].pluck("label")).to include("Marie Test")
    end

    it "met la dépense sur la note du membre et affiche le lien" do
      facture = cree_facture

      post paid_by_member_finance_purchase_invoice_path(facture), params: { human_id: marie.id }

      expect(facture.reload).to be_member_paid
      note = ExpenseReport.last
      expect(note.human).to eq(marie)
      follow_redirect!
      expect(inertia.props[:invoice]).to include("stage" => "member_paid", "editable" => false)
      expect(inertia.props[:settlingReports].sole).to include("human" => "Marie Test", "url" => finance_expense_report_path(note))
      expect(inertia.props[:member]).to be_nil

      get finance_expense_report_path(note)
      expect(inertia.props[:report]["lines"].sole["invoice"]["label"]).to eq("Règle la facture ##{facture.id}")
    end

    it "relie la dépense déjà déclarée au même montant" do
      facture = cree_facture
      note = ExpenseReport.create!(kind: "expenses", human: marie, legal_entity: entity, submitted_on: Date.new(2026, 6, 2))
      ticket = note.expense_lines.create!(spent_on: Date.new(2026, 6, 1), label: "Gaz", amount_cents: 12_000, receipt_on_paper: true)

      get finance_purchase_invoice_path(facture)
      expect(inertia.props[:member]["lines"].pluck("value")).to eq([ticket.id.to_s])

      post paid_by_member_finance_purchase_invoice_path(facture), params: { expense_line_id: ticket.id }

      expect(ticket.reload.purchase_invoice).to eq(facture)
      expect(note.expense_lines.count).to eq(1)
    end

    it "refuse sans membre" do
      facture = cree_facture

      post paid_by_member_finance_purchase_invoice_path(facture)

      expect(facture.reload).to be_to_process
      expect(flash[:alert]).to include("Choisis le membre")
    end

    it "ne se modifie plus, sauf à la remettre en traitement" do
      facture = cree_facture
      post paid_by_member_finance_purchase_invoice_path(facture), params: { human_id: marie.id }

      get edit_finance_purchase_invoice_path(facture)
      expect(response).to redirect_to(finance_purchase_invoice_path(facture))

      post reopen_finance_purchase_invoice_path(facture)
      expect(facture.reload).to be_to_process
    end
  end

  # Les notes de crédit fournisseurs (Michael, 2026-11-01).
  describe "une note de crédit" do
    it "s'encode depuis le formulaire, liée à la facture qu'elle corrige" do
      facture = cree_facture(total: 50_000)

      get new_finance_purchase_invoice_path(kind: "credit_note")
      expect(inertia.props[:invoice]["kind"]).to eq("credit_note")
      expect(inertia.props[:choices]["creditable"].pluck("value")).to eq([facture.id.to_s])

      post finance_purchase_invoices_path,
           params: { purchase_invoice: {
             kind: "credit_note", credited_invoice_id: facture.id,
             legal_entity_id: entity.id, third_party_id: antargaz.id, number: "NC-1",
             issued_on: "2026-06-10", total_euros: "200,00",
             purchase_invoice_lines_attributes: { "0" => { general_account_id: charges.id, amount_euros: "200,00" } }
           } }

      note = PurchaseInvoice.credit_notes.sole
      expect(note.credited_invoice).to eq(facture)
      expect(flash[:notice]).to eq("Note de crédit enregistrée.")

      post submit_finance_purchase_invoice_path(note)
      expect(note.reload.status_label).to eq("Imputée")
      expect(facture.reload.remaining_cents).to eq(30_000)

      get finance_purchase_invoice_path(note)
      expect(inertia.props[:invoice]).to include("totalCents" => -20_000)
      expect(inertia.props[:balance]).to include("imputedCents" => 20_000, "remainingCents" => 0)
      get finance_purchase_invoice_path(facture)
      expect(inertia.props[:invoice]["creditNotes"].sole).to include("name" => "NC-1", "cents" => -20_000)
    end

    it "se préremplit comme note de crédit depuis une pièce du mail lue comme telle" do
      account = MailAccount.create!(address: "compta@les4sources.be", purpose: "accounting")
      message = account.mail_messages.create!(message_id: "<nc@test>", from_address: "okioki@example.com",
                                              subject: "Credit note", received_at: Time.current)
      piece = message.mail_attachments.new(filename: "nc.pdf", content_type: "application/pdf", sha256: "abc",
                                           proposal: { "kind" => { "value" => "credit_note" },
                                                       "third_party_id" => { "value" => antargaz.id } })
      piece.file.attach(io: StringIO.new("%PDF-1.4"), filename: "nc.pdf", content_type: "application/pdf")
      piece.save!

      get new_finance_purchase_invoice_path(mail_attachment_id: piece.id)

      expect(inertia.props[:invoice]["kind"]).to eq("credit_note")
    end
  end

  # « Déjà réglée » à l'encodage (Michael, 2026-11-12).
  describe "une facture déjà réglée" do
    let!(:banque) { build_cash_account(entity, build_general_account(code: "550000", name: "Banque")) }
    let!(:marie) { Human.create!(name: "Marie Test") }

    def params_facture(**extra)
      { purchase_invoice: {
        legal_entity_id: entity.id, third_party_id: antargaz.id, number: "F-REG-1",
        issued_on: "2026-06-01", total_euros: "120,00",
        purchase_invoice_lines_attributes: { "0" => { general_account_id: charges.id, amount_euros: "120,00" } }
      }.merge(extra) }
    end

    it "enregistre une facture réglée par la banque, à comptabiliser hors « À payer »" do
      post finance_purchase_invoices_path, params: params_facture(settled_via: "bank", settled_on: "2026-06-03")

      facture = PurchaseInvoice.last
      expect(facture).to have_attributes(settled_via: "bank", settled_on: Date.new(2026, 6, 3), status: "to_process")
      expect(flash[:notice]).to include("Déjà réglée par la banque")
      follow_redirect!
      expect(inertia.props[:invoice]["settled"]).to eq("via" => "bank", "label" => "par la banque", "on" => "3 juin 2026")

      post submit_finance_purchase_invoice_path(facture)
      follow_redirect!
      expect(inertia.props[:invoice]["status"]).to eq("kind" => "pre", "label" => "Réglée, à rapprocher")
      expect(inertia.props).to include(bank: [], transfer: nil)
    end

    it "relie depuis la fiche la ligne du relevé déjà importée" do
      post finance_purchase_invoices_path, params: params_facture(settled_via: "bank")
      facture = PurchaseInvoice.last
      post submit_finance_purchase_invoice_path(facture)
      ligne = build_cash_entry(banque, amount_cents: -12_000, entry_date: Date.new(2026, 6, 4), label: "Carte Antargaz")

      get finance_purchase_invoice_path(facture)
      expect(inertia.props[:bank].sole).to include("id" => ligne.id, "title" => "Ligne ##{ligne.id} du 4 juin 2026", "amountCents" => -12_000)

      post record_bank_payment_finance_purchase_invoice_path(facture), params: { cash_entry_id: ligne.id }

      expect(facture.reload).to be_paid
      expect(flash[:notice]).to include("rapprochée")
    end

    it "remet dans « À payer » une facture qui n'était pas réglée" do
      post finance_purchase_invoices_path, params: params_facture(settled_via: "bank")
      facture = PurchaseInvoice.last
      post submit_finance_purchase_invoice_path(facture)

      post unsettle_finance_purchase_invoice_path(facture)

      expect(facture.reload.settled_via).to be_nil
      expect(PurchaseInvoice.payable).to include(facture)
    end

    it "propose la domiciliation à l'encodage et la sort du fichier de virements" do
      post finance_purchase_invoices_path, params: params_facture(settled_via: "direct_debit", due_on: "2026-06-20")
      facture = PurchaseInvoice.last
      expect(facture).to have_attributes(settled_via: "direct_debit", settled_on: Date.new(2026, 6, 20))

      post submit_finance_purchase_invoice_path(facture)
      follow_redirect!
      expect(inertia.props[:invoice]).to include("stage" => "to_pay", "status" => { "kind" => "pre", "label" => "Domiciliée" })
      expect(PurchaseInvoice.payable).to include(facture)
    end

    it "domicilie depuis la fiche une facture déjà « À payer », puis la remet à virer" do
      post finance_purchase_invoices_path, params: params_facture(due_on: "2026-06-20")
      facture = PurchaseInvoice.last
      post submit_finance_purchase_invoice_path(facture)
      get finance_purchase_invoice_path(facture)
      expect(inertia.props[:transfer]["dueOn"]).to eq("2026-06-20")

      post declare_settlement_finance_purchase_invoice_path(facture), params: { settled_via: "direct_debit", settled_on: "2026-06-25" }

      expect(facture.reload).to have_attributes(settled_via: "direct_debit", settled_on: Date.new(2026, 6, 25), status: "to_pay")
      expect(flash[:notice]).to include("Facture domiciliée")

      post unsettle_finance_purchase_invoice_path(facture)
      expect(facture.reload.settled_via).to be_nil
    end

    it "sort de « À payer » une facture réglée par compensation, avec sa précision dans les notes" do
      post finance_purchase_invoices_path, params: params_facture
      facture = PurchaseInvoice.last
      post submit_finance_purchase_invoice_path(facture)

      post declare_settlement_finance_purchase_invoice_path(facture),
           params: { settled_via: "offset", settled_on: "2026-10-30", reason: "dettes de la SRL envers la SSI" }

      expect(facture.reload).to have_attributes(settled_via: "offset", settled_on: Date.new(2026, 10, 30), status: "to_pay")
      expect(facture.notes).to include("Réglée par compensation : dettes de la SRL envers la SSI")
      expect(PurchaseInvoice.payable).not_to include(facture)
      follow_redirect!
      expect(inertia.props[:invoice]["status"]).to eq("kind" => "todo", "label" => "Compensée, à justifier")
      expect(inertia.props).to include(transfer: nil, bank: nil)
    end

    it "refuse de domicilier une note de crédit" do
      note = PurchaseInvoice.create!(legal_entity: entity, third_party: antargaz, kind: "credit_note",
                                     issued_on: Date.new(2026, 6, 1), total_cents: 1_000)

      post declare_settlement_finance_purchase_invoice_path(note), params: { settled_via: "direct_debit" }

      expect(note.reload.settled_via).to be_nil
    end

    it "met une facture payée par un membre sur sa note de frais dès l'enregistrement" do
      post finance_purchase_invoices_path, params: params_facture(settled_via: "member", settled_by_human_id: marie.id)

      facture = PurchaseInvoice.last
      expect(facture).to be_member_paid
      expect(facture.settled_via).to be_nil
      expect(ExpenseReport.last.human).to eq(marie)
      expect(flash[:notice]).to include("Payée par Marie Test")
    end

    it "enregistre quand même la facture si le membre manque, et le dit" do
      post finance_purchase_invoices_path, params: params_facture(settled_via: "member")

      expect(PurchaseInvoice.last).to be_to_process
      expect(flash[:alert]).to include("Choisis le membre qui a payé")
    end
  end
end
