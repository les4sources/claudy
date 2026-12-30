require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Epic #240, phase 6 — le registre des factures de vente.
#
# Claudy n'ÉMET pas de facture de vente : elles sortent d'OkiOki, qui n'a pas
# d'API. Il les enregistre, les relie à ce qu'elles facturent — c'est ce lien
# qui empêche un séjour de partir deux fois en facture — et dit lesquelles sont
# payées, par rapprochement bancaire et jamais par une case cochée.
RSpec.describe "Comptabilité — factures de vente (epic #240, phase 6)", type: :request do
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders

  let(:user) { User.create!(email: "compta-ventes@les4sources.be", password: "password123") }
  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:customer) { Customer.create!(first_name: "Camille", last_name: "Renard", email: "camille@example.org") }
  let!(:stay) do
    Stay.create!(customer: customer, arrival_date: Date.new(2026, 6, 1), departure_date: Date.new(2026, 6, 4),
                 total_amount_cents: 130_000, invoice_status: "requested")
  end

  before { sign_in user }

  def build_invoice(number: "2026-001", **attrs)
    SalesInvoice.create!({ legal_entity: entity, customer: customer, number: number,
                           issued_on: Date.new(2026, 6, 10), total_cents: 130_000 }.merge(attrs))
  end

  describe "le modèle" do
    it "exige un numéro, une date et un montant positif" do
      expect(SalesInvoice.new(legal_entity: entity)).not_to be_valid
      expect(SalesInvoice.new(legal_entity: entity, number: "X", issued_on: Date.current, total_cents: 0))
        .not_to be_valid
    end

    # Deux « 2026-001 » coexistent légitimement entre la fondation et la SRL :
    # le numéro OkiOki est unique PAR ENTITÉ.
    it "refuse deux fois le même numéro dans la même entité" do
      build_invoice
      doublon = SalesInvoice.new(legal_entity: entity, number: "2026-001",
                                 issued_on: Date.current, total_cents: 1_000)

      expect(doublon).not_to be_valid
    end

    it "accepte le même numéro dans une autre entité" do
      build_invoice
      autre = build_legal_entity(name: "Marco & Vespucci")

      expect(SalesInvoice.new(legal_entity: autre, number: "2026-001",
                              issued_on: Date.current, total_cents: 1_000)).to be_valid
    end

    # C'EST L'INVARIANT DE LA PHASE.
    it "refuse de rattacher deux fois la même réservation" do
      premiere = build_invoice
      premiere.sales_invoice_sources.create!(source: stay)
      seconde = build_invoice(number: "2026-002")

      lien = seconde.sales_invoice_sources.new(source: stay)

      expect(lien).not_to be_valid
      expect { lien.save(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end
  end

  describe "SalesInvoices::Register" do
    it "crée la facture, la relie au séjour et sort la ligne de la file" do
      service = SalesInvoices::Register.new(source: stay, legal_entity: entity, number: "2026-007",
                                            issued_on: Date.new(2026, 6, 10), total_cents: 130_000)
      service.run!

      facture = service.invoice
      expect(facture.number).to eq("2026-007")
      expect(facture.status).to eq("issued")
      expect(facture.sources).to eq([stay])
      expect(stay.reload.invoice_status).to eq("sent")
    end

    it "refuse une source déjà facturée" do
      SalesInvoices::Register.new(source: stay, legal_entity: entity, number: "2026-007",
                                  issued_on: Date.current, total_cents: 130_000).run!

      expect do
        SalesInvoices::Register.new(source: stay, legal_entity: entity, number: "2026-008",
                                    issued_on: Date.current, total_cents: 130_000).run!
      end.to raise_error(SalesInvoices::Register::AlreadyInvoiced)

      expect(SalesInvoice.count).to eq(1)
    end

    # Les deux moitiés tombent ensemble, ou pas du tout : une facture
    # enregistrée sans le passage en « envoyée » laisserait le travail à refaire.
    it "ne laisse pas de facture derrière lui quand le numéro est refusé" do
      build_invoice(number: "2026-009")

      expect do
        SalesInvoices::Register.new(source: stay, legal_entity: entity, number: "2026-009",
                                    issued_on: Date.current, total_cents: 130_000).run!
      end.to raise_error(ActiveRecord::RecordInvalid)

      expect(SalesInvoice.where(number: "2026-009").count).to eq(1)
      expect(stay.reload.invoice_status).to eq("requested")
    end
  end

  describe "la file Facturation" do
    it "propose « Enregistrer la facture » plutôt que le simple marquage" do
      get invoicing_path

      expect(response).to have_http_status(:ok)
      expect(inertia.props[:past].first["invoiceUrl"]).to eq(new_finance_sales_invoice_path(kind: "stay", source_id: stay.id))
    end

    it "pré-remplit le montant depuis le séjour" do
      get new_finance_sales_invoice_path(kind: "stay", source_id: stay.id)

      expect_inertia.to render_component("finance/sales_invoices/new_booked")
      expect(inertia.props[:invoice]).to include("totalCents" => 130_000)
    end

    it "signale une réservation déjà facturée" do
      SalesInvoices::Register.new(source: stay, legal_entity: entity, number: "2026-010",
                                  issued_on: Date.current, total_cents: 130_000).run!

      get new_finance_sales_invoice_path(kind: "stay", source_id: stay.id)

      expect(inertia.props[:source]["invoiced"]).to include("number" => "2026-010")
    end

    it "enregistre la facture et renvoie sur la file" do
      post finance_sales_invoices_path(kind: "stay", source_id: stay.id),
           params: { sales_invoice: { legal_entity_id: entity.id, number: "2026-011",
                                      issued_on: "2026-06-10", total: "1300,00" } }

      expect(response).to redirect_to(invoicing_path)
      expect(SalesInvoice.find_by(number: "2026-011").total_cents).to eq(130_000)
      expect(stay.reload.invoice_status).to eq("sent")
    end

    it "réaffiche le formulaire avec l'erreur sur un doublon de numéro" do
      build_invoice(number: "2026-012")

      post finance_sales_invoices_path(kind: "stay", source_id: stay.id),
           params: { sales_invoice: { legal_entity_id: entity.id, number: "2026-012",
                                      issued_on: "2026-06-10", total: "1300,00" } }

      expect(response).to redirect_to(new_finance_sales_invoice_path(kind: "stay", source_id: stay.id))
      follow_redirect!
      expect(inertia.props[:errors]["number"]).to include("existe déjà pour cette entité")
      expect(stay.reload.invoice_status).to eq("requested")
    end
  end

  # Michael, 2026-12-30 : une facture OkiOki pour deux séjours.
  describe "une facture pour plusieurs séjours" do
    let!(:second) do
      Stay.create!(customer: customer, arrival_date: Date.new(2026, 7, 1), departure_date: Date.new(2026, 7, 1),
                   total_amount_cents: 6_000, invoice_status: "requested")
    end
    let!(:facture) do
      SalesInvoices::Register.new(source: stay, legal_entity: entity, number: "2026-129",
                                  issued_on: Date.new(2026, 7, 10), total_cents: 136_000).run!
    end

    def rattacher(source = second, invoice = facture)
      post finance_sales_invoice_sources_path, params: { sales_invoice_id: invoice.id, source: "stay-#{source.id}" }
    end

    it "propose la facture existante depuis la file, et la réservation depuis la fiche" do
      get new_finance_sales_invoice_path(kind: "stay", source_id: second.id)
      expect(inertia.props[:existing]).to include("source" => "stay-#{second.id}")
      expect(inertia.props[:existing]["options"].sole).to include("value" => facture.id.to_s, "label" => a_string_starting_with("2026-129"))

      get finance_sales_invoice_path(facture)
      expect(inertia.props[:attachSource]["options"].sole["value"]).to eq("stay-#{second.id}")
      expect(inertia.props[:sources].sole["detachUrl"]).to be_nil
    end

    it "rattache le deuxième séjour sans toucher à la facture, et le sort de la file" do
      expect { rattacher }.not_to change(SalesInvoice, :count)

      expect(response).to redirect_to(finance_sales_invoice_path(facture))
      expect(facture.reload.sources).to contain_exactly(stay, second)
      expect(facture.total_cents).to eq(136_000)
      expect(second.reload.invoice_status).to eq("sent")
      get invoicing_path
      expect(inertia.props[:past]).to be_empty
    end

    it "refuse un séjour déjà facturé, et une facture passée au journal Ventes" do
      rattacher(stay)
      expect(flash[:alert]).to include("déjà rattachée à Facture 2026-129")

      facture.update_columns(posting_mode: "on_issue")
      rattacher
      expect(flash[:alert]).to include("n'est pas la facture d'une réservation")
      expect(second.reload.invoice_status).to eq("requested")
    end

    it "détache une erreur, jamais la dernière réservation ni une facture encaissée" do
      rattacher
      lien = SalesInvoiceSource.find_by!(source: second)

      banque = build_general_account(code: "550000", name: "Banque")
      build_fiscal_year(entity)
      ligne = build_cash_entry(build_cash_account(entity, banque), amount_cents: 1_000, entry_date: Date.new(2026, 7, 15), label: "Acompte")
      part = ligne.cash_allocations.create!(general_account: banque, legal_entity: entity, document: facture, amount_cents: 500)
      delete finance_sales_invoice_source_path(lien)
      expect(flash[:alert]).to include("Un encaissement est rapproché")

      part.destroy!
      delete finance_sales_invoice_source_path(lien)
      expect(second.reload.invoice_status).to eq("requested")
      expect(facture.reload.sources).to eq([stay])

      delete finance_sales_invoice_source_path(facture.sales_invoice_sources.sole)
      expect(flash[:alert]).to include("la seule réservation")
    end
  end

  describe "l'écran Ventes" do
    def numeros = inertia.props[:invoices].pluck("number")

    it "liste les factures avec leurs totaux" do
      build_invoice(number: "2026-020")
      build_invoice(number: "2026-021", total_cents: 50_000, status: "paid", paid_on: Date.new(2026, 7, 1))

      get finance_sales_invoices_path

      expect_inertia.to render_component("finance/sales_invoices/index")
      expect(numeros).to contain_exactly("2026-020", "2026-021")
      expect(inertia.props[:totals]).to eq("count" => 2, "invoicedCents" => 180_000, "unpaidCents" => 130_000)
    end

    it "filtre par statut" do
      build_invoice(number: "2026-020")
      build_invoice(number: "2026-021", total_cents: 50_000, status: "paid")

      get finance_sales_invoices_path(status: "paid")

      expect(numeros).to eq(["2026-021"])
    end

    it "filtre par période et par numéro" do
      build_invoice(number: "2026-030", issued_on: Date.new(2026, 1, 15))
      build_invoice(number: "2026-031", issued_on: Date.new(2026, 8, 15))

      get finance_sales_invoices_path(from: "2026-06-01")
      expect(numeros).to eq(["2026-031"])

      get finance_sales_invoices_path(q: "030")
      expect(numeros).to eq(["2026-030"])
    end

    it "montre la fiche avec le séjour facturé" do
      facture = build_invoice(number: "2026-040")
      facture.sales_invoice_sources.create!(source: stay)

      get finance_sales_invoice_path(facture)

      expect_inertia.to render_component("finance/sales_invoices/show")
      expect(inertia.props[:invoice]).to include("label" => "Facture 2026-040", "remainingCents" => 130_000)
      expect(inertia.props[:posting]["mode"]).to eq("on_payment")
      expect(inertia.props[:sources].sole).to include("url" => stay_path(stay))
    end

    it "pose l'entrée « Ventes » dans la sous-navigation Comptabilité" do
      get finance_sales_invoices_path

      expect(current_subnav_label(:accounting)).to eq("Ventes")
    end
  end

  describe "la modification d'une facture" do
    it "propose « Modifier la facture » sur la fiche et ouvre le formulaire pré-rempli" do
      facture = build_invoice(number: "2026-050")

      get finance_sales_invoice_path(facture)
      expect(inertia.props[:urls]["edit"]).to eq(edit_finance_sales_invoice_path(facture))

      get edit_finance_sales_invoice_path(facture)
      expect_inertia.to render_component("finance/sales_invoices/edit_booked")
      expect(inertia.props[:invoice]).to include("number" => "2026-050", "totalCents" => 130_000)
    end

    it "corrige numéro, date, montant et notes sans toucher au lien facturé" do
      facture = build_invoice(number: "2026-051")
      facture.sales_invoice_sources.create!(source: stay)

      patch finance_sales_invoice_path(facture),
            params: { sales_invoice: { legal_entity_id: entity.id, number: " 2026-052 ", issued_on: "2026-06-12",
                                       total: "1250,50", notes: "Remise accordée" } }

      expect(response).to redirect_to(finance_sales_invoice_path(facture))
      facture.reload
      expect(facture.number).to eq("2026-052")
      expect(facture.issued_on).to eq(Date.new(2026, 6, 12))
      expect(facture.total_cents).to eq(125_050)
      expect(facture.notes).to eq("Remise accordée")
      expect(facture.sources).to eq([stay])
    end

    it "remplace le PDF quand on en joint un nouveau, et garde l'ancien sinon" do
      facture = build_invoice(number: "2026-053")
      facture.document.attach(io: StringIO.new("%PDF-1.4 ancien"), filename: "ancien.pdf", content_type: "application/pdf")
      nouveau = Rack::Test::UploadedFile.new(StringIO.new("%PDF-1.4 nouveau"), "application/pdf", original_filename: "nouveau.pdf")

      patch finance_sales_invoice_path(facture),
            params: { sales_invoice: { legal_entity_id: entity.id, number: "2026-053", issued_on: "2026-06-10",
                                       total: "1300,00" } }
      expect(facture.reload.document.filename.to_s).to eq("ancien.pdf")

      patch finance_sales_invoice_path(facture),
            params: { sales_invoice: { legal_entity_id: entity.id, number: "2026-053", issued_on: "2026-06-10",
                                       total: "1300,00", document: nouveau } }
      expect(facture.reload.document.filename.to_s).to eq("nouveau.pdf")
    end

    it "réaffiche le formulaire avec l'erreur sur un doublon de numéro" do
      build_invoice(number: "2026-054")
      facture = build_invoice(number: "2026-055")

      patch finance_sales_invoice_path(facture),
            params: { sales_invoice: { legal_entity_id: entity.id, number: "2026-054", issued_on: "2026-06-10",
                                       total: "1300,00" } }

      expect(response).to redirect_to(edit_finance_sales_invoice_path(facture))
      follow_redirect!
      expect(inertia.props[:errors]["number"]).to include("existe déjà pour cette entité")
      expect(facture.reload.number).to eq("2026-055")
    end

    # Le statut vient du rapprochement : relever le montant au-dessus de ce qui
    # est affecté ramène une facture payée à « émise ».
    it "recalcule le statut payé quand le montant change" do
      build_fiscal_year(entity)
      compte = build_cash_account(entity, build_general_account(code: "550000", name: "Banque"))
      recettes = build_general_account(code: "706000", name: "Recettes", klass: 7, nature: "revenue")
      facture = build_invoice(number: "2026-056")
      build_cash_entry(compte).cash_allocations.create!(general_account: recettes, legal_entity: entity,
                                                        document: facture, amount_cents: 130_000)
      SalesInvoices::RefreshPayment.new(sales_invoice: facture).run!
      expect(facture.reload).to be_paid

      patch finance_sales_invoice_path(facture),
            params: { sales_invoice: { legal_entity_id: entity.id, number: "2026-056", issued_on: "2026-06-10",
                                       total: "1500,00" } }

      expect(facture.reload.status).to eq("issued")
      expect(facture.paid_on).to be_nil
    end
  end

  # Michael, 2026-10-30 : une facture sans réservation s'enregistre depuis
  # l'écran Ventes, avec son tiers et ses lignes, et part au journal Ventes.
  describe "une facture sans réservation" do
    let!(:fiscal_year) { build_fiscal_year(entity) }
    let!(:clients) { build_general_account(code: "400000", name: "Clients", klass: 4, nature: "asset") }
    let!(:salles) { build_general_account(code: "701002", name: "Location de salles", klass: 7, nature: "revenue") }
    let!(:croix_rouge) { ThirdParty.create!(name: "Croix-Rouge", kind: "customer") }

    def poster(numero: "2026-112", montant: "290", ligne: "290")
      post finance_sales_invoices_path, params: { sales_invoice: {
        kind: "invoice", third_party_id: croix_rouge.id, legal_entity_id: entity.id, number: numero,
        issued_on: "2026-10-05", total: montant,
        sales_invoice_lines_attributes: { "0" => { general_account_id: salles.id, label: "Salle", entered_euros: ligne, vat_rate: "0" } }
      } }
    end

    it "affiche le formulaire libre" do
      get new_finance_sales_invoice_path

      expect_inertia.to render_component("finance/sales_invoices/new")
      expect(inertia.props[:choices]["thirdParties"]).to include("value" => croix_rouge.id.to_s, "label" => "Croix-Rouge")
      expect(inertia.props[:choices]["accounts"].pluck("label")).to eq([salles.to_s])
      # La fondation est exemptée : ses lignes partent à 0 %.
      expect(inertia.props[:choices]["entities"].sole).to include("vatSubject" => false)
      expect(inertia.props[:invoice]["lines"].sole).to include("vatRate" => "0", "amountCents" => nil)
    end

    it "enregistre la facture et passe son écriture" do
      expect { poster }.to change(SalesInvoice, :count).by(1).and change(JournalEntry, :count).by(1)

      facture = SalesInvoice.last
      expect(response).to redirect_to(finance_sales_invoice_path(facture))
      expect(facture).to have_attributes(third_party: croix_rouge, total_cents: 29_000, posting_mode: "on_issue")

      get finance_sales_invoice_path(facture)
      expect(inertia.props[:invoice]).to include("thirdParty" => "Croix-Rouge")
      expect(inertia.props[:lines].sole).to include("label" => "Salle", "totalCents" => 29_000)
      expect(inertia.props[:posting]).to include("mode" => "posted", "entry" => include("reference" => "Ventes 2026/1"))
      expect(inertia.props[:urls]["creditNote"]).to eq(new_finance_sales_invoice_path(type: "credit_note", credited_invoice_id: facture.id))

      get finance_sales_invoices_path(third_party_id: croix_rouge.id)
      expect(inertia.props[:invoices].sole).to include("number" => "2026-112", "customer" => "Croix-Rouge")
    end

    it "refuse des lignes qui ne font pas le total, sans rien écrire" do
      expect { poster(ligne: "200") }.not_to change(JournalEntry, :count)

      expect(response).to redirect_to(new_finance_sales_invoice_path(type: "invoice"))
      follow_redirect!
      expect(inertia.props[:errors]["base"]).to include("Les lignes font")
    end

    it "corrige la facture par contre-passation" do
      poster
      facture = SalesInvoice.last
      ancienne = facture.journal_entry

      get edit_finance_sales_invoice_path(facture)
      expect(inertia.props[:invoice]).to include("posted" => true)

      patch finance_sales_invoice_path(facture), params: { sales_invoice: {
        kind: "invoice", third_party_id: croix_rouge.id, legal_entity_id: entity.id, number: "2026-112",
        issued_on: "2026-10-05", total: "300",
        sales_invoice_lines_attributes: { "0" => { id: facture.sales_invoice_lines.first.id, general_account_id: salles.id,
                                                   entered_euros: "300", vat_rate: "0" } }
      } }

      expect(response).to redirect_to(finance_sales_invoice_path(facture))
      expect(facture.reload.total_cents).to eq(30_000)
      expect(JournalEntry.where(reversal_of: ancienne)).to exist
    end

    it "retire la facture en contre-passant son écriture" do
      poster
      facture = SalesInvoice.last

      delete finance_sales_invoice_path(facture)

      expect(response).to redirect_to(finance_sales_invoices_path)
      expect(JournalEntry.where(reversal_of: facture.journal_entry_id)).to exist
    end
  end

  describe "rattacher des écritures existantes" do
    let!(:fiscal_year) { build_fiscal_year(entity) }
    let!(:clients) { build_general_account(code: "400000", name: "Clients", klass: 4, nature: "asset") }
    let!(:salles) { build_general_account(code: "701002", name: "Location de salles", klass: 7, nature: "revenue") }
    let!(:ciep) { ThirdParty.create!(name: "CIEP Namur", kind: "customer") }

    def vente(libelle, cents, tiers: ciep)
      Accounting::PostDocument.new(
        legal_entity: entity, journal: "sales", entry_date: Date.new(2026, 9, 28), label: libelle,
        lines: [{ account: clients, debit_cents: cents, credit_cents: 0, third_party: tiers },
                { account: salles, debit_cents: 0, credit_cents: cents }]
      ).run!
    end

    it "liste les écritures sans facture, et les rattache sans nouvelle écriture" do
      lisible = vente("2026-094 CIEP Namur - ateliers", 75_000)
      sans_tiers = vente("Location salle", 20_000, tiers: nil)

      get attachable_finance_sales_invoices_path(legal_entity_id: entity.id, year: 2026)
      expect_inertia.to render_component("finance/sales_invoices/attachable")
      expect(inertia.props[:ready]).to eq(1)
      expect(inertia.props[:entries]).to contain_exactly(
        include("reference" => lisible.reference, "number" => "2026-094", "thirdParty" => "CIEP Namur"),
        include("reference" => sans_tiers.reference, "thirdParty" => nil)
      )

      expect { post attach_all_finance_sales_invoices_path(legal_entity_id: entity.id, year: 2026) }
        .to change(SalesInvoice, :count).by(1)
      expect(JournalEntry.count).to eq(2)
      expect(SalesInvoice.last).to have_attributes(number: "2026-094", journal_entry: lisible, third_party: ciep)

      post attach_finance_sales_invoices_path, params: { journal_entry_id: sans_tiers.id, number: "2026-095", third_party_id: ciep.id }
      expect(flash[:notice]).to include("Facture 2026-095 rattachée à #{sans_tiers.reference}")

      get attachable_finance_sales_invoices_path(legal_entity_id: entity.id, year: 2026)
      expect(inertia.props[:entries]).to be_empty

      get finance_sales_invoice_path(SalesInvoice.last)
      expect(inertia.props[:posting]["mode"]).to eq("attached")
    end
  end
end
