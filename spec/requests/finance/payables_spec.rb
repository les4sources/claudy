require "rails_helper"
require Rails.root.join("spec/support/finance_builders")
require Rails.root.join("spec/support/revenue_share_builders")

# Epic #240, phase 4 — la file « À payer ».
#
# L'écran du mercredi matin devant Triodos : qu'est-ce que je vire aujourd'hui,
# à qui, sur quel compte, avec quelle communication.
RSpec.describe "Comptabilité > À payer", type: :request do
  include_context "en décembre 2026"

  include Devise::Test::IntegrationHelpers
  include FinanceBuilders
  include RevenueShareBuilders

  let(:user) { User.create!(email: "compta-payables@les4sources.be", password: "password123") }
  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:fiscal_year) { build_fiscal_year(entity) }
  let!(:charges) { build_general_account(code: "612000", name: "Énergie", klass: 6, nature: "expense") }
  let!(:fournisseurs) { build_general_account(code: "440000", name: "Fournisseurs", klass: 4, nature: "liability") }
  let!(:antargaz) { ThirdParty.create!(name: "Antargaz", kind: "supplier", iban: "BE68539007547034") }
  let!(:sans_compte) { ThirdParty.create!(name: "Le Maraîcher", kind: "supplier") }

  before { sign_in user }

  def facture(tiers: antargaz, total: 12_000, number: "F-1", due_on: nil, payable: true)
    f = PurchaseInvoice.create!(legal_entity: entity, third_party: tiers, number: number,
                               issued_on: Date.new(2026, 6, 1), due_on: due_on, total_cents: total)
    f.purchase_invoice_lines.create!(general_account: charges, amount_cents: total)
    payable ? PurchaseInvoices::Advance.new(purchase_invoice: f).submit! : f.reload
  end

  # Les dettes de la file, celles qu'on vire.
  def rows = inertia.props[:rows]
  def current_entity = inertia.props[:entities].find { |segment| segment["current"] }["label"]

  it "dit son vide plutôt que d'afficher une liste creuse" do
    get finance_payables_path

    expect(response).to have_http_status(:ok)
    expect_inertia.to render_component("finance/payables/index")
    expect(rows).to be_empty
    expect(inertia.props[:entityName]).to be_nil
  end

  it "liste les factures « à payer », avec IBAN, communication et total" do
    facture(due_on: Date.current + 10)

    get finance_payables_path

    expect(rows.sole).to include("beneficiary" => "Antargaz", "iban" => "BE68539007547034", "communication" => "F-1",
                                 "remainingCents" => 12_000, "daysLate" => 0)
    expect(rows.sole["label"]).to include("F-1")
    expect(inertia.props[:totals]).to include("cents" => 12_000, "count" => 1)
    expect(subnav(:accounting)).to be_present
  end

it "propose la communication structurée de la facture plutôt que son numéro" do
  facture.update!(payment_reference: "+++000/0024/11862+++")

  get finance_payables_path

  expect(rows.sole["communication"]).to eq("+++000/0024/11862+++")
end

  # Michael (2026-10-30) : « les achats non payés ne se trouvent pas sur cette
  # page ». Une facture à traiter n'est pas dans la file ni dans le total, mais
  # dans son propre encart : son échéance court déjà.
  it "met une facture pas encore validée à part, hors total" do
    facture(number: "BROUILLON", due_on: Date.current - 3, payable: false)

    get finance_payables_path

    expect(rows).to be_empty
    expect(inertia.props[:totals]["cents"]).to eq(0)
    expect(inertia.props[:notReady]).to include("cents" => 12_000)
    expect(inertia.props[:notReady]["rows"].sole).to include("number" => "BROUILLON", "status" => "À traiter", "daysLate" => 3)
  end

  # Michael (2026-10-30) : des factures OkiOki « que je sais non payées »
  # restaient dans la boîte de réception, invisibles ici.
  describe "factures reçues par mail, pas encore encodées" do
    let(:account) { MailAccount.create!(address: "compta@les4sources.be", purpose: "accounting") }

    def piece(subject:, total:, number:, due_on: nil, status: "pending", kind: "invoice", issued_on: "2026-10-09",
              legal_entity: entity, content_type: "application/pdf", source: "jev")
      message = MailMessage.create!(mail_account: account, message_id: "#{subject}-#{content_type}@okioki.be",
                                    subject: subject, from_address: "noreply@okioki.be",
                                    received_at: Time.zone.parse("2026-10-09 10:00"), status: status)
      proposal = { "kind" => kind, "total_cents" => total, "number" => number, "issued_on" => issued_on,
                   "due_on" => due_on&.iso8601, "legal_entity_id" => legal_entity&.id, "supplier_name" => subject }
      message.mail_attachments.create!(filename: "#{number}.pdf", content_type: content_type, sha256: SecureRandom.hex(32),
                                       proposal: proposal.compact.transform_values { |v| { "value" => v, "source" => source } })
    end

    def unencoded = inertia.props[:unencoded]

    it "les montre hors total, en retard en évidence, avec de quoi les encoder" do
      grange = piece(subject: "Ferme de Grange", total: 74_287, number: "FAC/2026/00130", due_on: Date.current - 6)

      get finance_payables_path

      expect(rows).to be_empty
      expect(unencoded["rows"].sole).to include("name" => "Ferme de Grange", "number" => "FAC/2026/00130", "daysLate" => 6, "amountCents" => 74_287,
                                                "encodeUrl" => new_finance_purchase_invoice_path(mail_attachment_id: grange.id))
    end

    it "ne compte qu'une fois les deux mails qu'OkiOki envoie pour une facture, et laisse une note de crédit hors total" do
      piece(subject: "Marco PDF", total: 12_100, number: "2026-045")
      piece(subject: "Marco UBL", total: 12_100, number: "2026 045", content_type: "application/xml", source: "ubl")
      piece(subject: "Frennet", total: 10_000, number: "26030", kind: "credit_note")

      get finance_payables_path

      expect(unencoded["cents"]).to eq(12_100)
      expect(unencoded["rows"].to_h { |row| [row["name"], row["amountCents"]] }).to eq("Marco UBL" => 12_100, "Frennet" => -10_000)
      expect(unencoded["rows"].find { |row| row["name"] == "Frennet" }["status"]).to include("Note de crédit")
    end

    it "écarte ce qui est déjà encodé, ignoré, sans montant ou à une autre structure" do
      facture(number: "VOO-1", total: 1_815, payable: false).update!(issued_on: Date.new(2026, 10, 9))
      srl = build_legal_entity(name: "Domaine d'Ahinvaux SRL")
      piece(subject: "Orange lu de travers", total: 1_815, number: "0022172946")
      piece(subject: "Ignorée", total: 551_987, number: "2026-013", status: "ignored")
      piece(subject: "Conditions générales", total: nil, number: nil)
      piece(subject: "Pour la SRL", total: 5_000, number: "S-1", legal_entity: srl)
      piece(subject: "Rappel", total: 5_000, number: "R-1", kind: "reminder")

      get finance_payables_path(legal_entity_id: entity.id)

      expect(unencoded["rows"]).to be_empty
    end
  end

  # L'ordre de l'écran est l'ordre dans lequel on paie, pas l'ordre de saisie.
  it "trie par échéance, les sans-échéance en dernier" do
    facture(number: "TARD", due_on: Date.current + 30)
    facture(number: "TOT", due_on: Date.current + 2)
    facture(number: "JAMAIS", due_on: nil)

    get finance_payables_path

    expect(rows.map { |row| row["communication"] }).to eq(%w[TOT TARD JAMAIS])
  end

  it "met le retard en évidence, avec le nombre de jours" do
    facture(number: "RETARD", due_on: Date.current - 7)

    get finance_payables_path

    expect(rows.sole["daysLate"]).to eq(7)
    expect(inertia.props[:totals]).to include("overdueCount" => 1, "overdueCents" => 12_000)
  end

  # On ne CACHE jamais un payable sans IBAN : faire disparaître une dette parce
  # qu'il manque une coordonnée est la meilleure façon de ne jamais la payer.
  it "garde dans la liste une facture dont le tiers n'a pas d'IBAN, en la marquant" do
    facture(tiers: sans_compte, number: "SANS-IBAN", due_on: Date.current + 5)

    get finance_payables_path

    expect(rows.sole).to include("beneficiary" => "Le Maraîcher", "iban" => nil)
    expect(inertia.props[:totals]["withoutIban"]).to eq(1)
  end

  it "montre ce qui est déjà rapproché sur un paiement partiel" do
    f = facture(due_on: Date.current + 5)
    banque = build_cash_account(entity, build_general_account(code: "550000", name: "Banque"))
    acompte = build_cash_entry(banque, amount_cents: -5_000, label: "Acompte")
    acompte.cash_allocations.create!(general_account: fournisseurs, legal_entity: entity,
                                     third_party: antargaz, document: f, amount_cents: -5_000)

    get finance_payables_path

    expect(rows.sole).to include("allocatedCents" => 5_000, "remainingCents" => 7_000)
  end

  it "est atteignable depuis la sous-navigation Comptabilité" do
    get finance_payables_path

    expect(subnav_links(:accounting)).to include(hash_including("path" => finance_payables_path, "current" => true))
  end

  # Michael (2026-10-30) : « on ne comprend pas s'il s'agit de toutes les
  # structures ou d'une seule ». Le filtre « Structure » en haut de page.
  describe "filtre « Structure »" do
    let!(:srl) { build_legal_entity(name: "Les 4 Sources SRL", form: "srl") }
    let!(:srl_year) { build_fiscal_year(srl) }

    before do
      facture(number: "FONDATION-1", due_on: Date.current + 5)
      f = PurchaseInvoice.create!(legal_entity: srl, third_party: antargaz, number: "SRL-1",
                                  issued_on: Date.new(2026, 6, 1), due_on: Date.current + 3, total_cents: 5_000)
      f.purchase_invoice_lines.create!(general_account: charges, amount_cents: 5_000)
      PurchaseInvoices::Advance.new(purchase_invoice: f).submit!
    end

    it "montre toutes les structures par défaut, chaque ligne avec la sienne" do
      get finance_payables_path

      expect(current_entity).to eq("Toutes")
      expect(rows.to_h { |row| [row["communication"], row["entity"]] })
        .to eq("FONDATION-1" => "Fondation Les 4 Sources", "SRL-1" => "Les 4 Sources SRL")
      expect(inertia.props[:totals]["cents"]).to eq(17_000)
    end

    it "ne garde que la structure choisie, total compris" do
      get finance_payables_path(legal_entity_id: srl.id)

      expect(rows.sole["communication"]).to eq("SRL-1")
      expect(inertia.props[:totals]["cents"]).to eq(5_000)
      expect(current_entity).to eq("Les 4 Sources SRL")
    end

    it "dit son vide pour la structure choisie" do
      vide = build_legal_entity(name: "SSI Ahinvaux", form: "simple_company")

      get finance_payables_path(legal_entity_id: vide.id)

      expect(rows).to be_empty
      expect(inertia.props[:entityName]).to eq("SSI Ahinvaux")
    end
  end

  # Un relevé de porteur n'a pas de colonne d'entité : c'est l'écriture d'achat
  # qui la porte.
  describe "Payable#payable_legal_entity" do
    it "lit la structure de l'écriture d'achat quand le document n'en a pas" do
      build_general_account(code: GeneralAccount::CONTRIBUTOR_FEE_CODE, name: "Rémunérations", klass: 6, nature: "expense")
      carrier = Human.create!(name: "Sébastien", email: "seb@les4sources.be")
      experience = Experience.create!(name: "Vannerie", human: carrier, team: Team.create!(name: "Transmission"), duration_hours: 2)
      customer = Customer.create!(email: "lea@example.com", first_name: "Léa", customer_type: "individual")
      stay = Stay.create!(customer: customer, status: "confirmed", arrival_date: Date.current - 40, departure_date: Date.current - 38)
      slot = ExperienceAvailability.create!(experience: experience, available_on: Date.current - 30, starts_at: "10:00", duration_minutes: 120)
      ExperienceBooking.create!(experience_availability: slot, stay: stay, participants: 2, status: "confirmed")
                       .update_columns(outcome: "held", outcome_recorded_at: Time.current)
      releve = CarrierStatements::Generate.new(human: carrier, period_from: Date.current - 60, period_to: Date.current).run!
      CarrierStatements::Issue.new(statement: releve).run!

      expect(releve.reload.payable_legal_entity).to eq(entity)
      expect(Finance::PayableQueue.new(legal_entity: entity).rows).to include(releve)
      expect(Finance::PayableQueue.new(legal_entity: build_legal_entity(name: "Autre", form: "srl")).rows).to be_empty
    end
  end

  # Michael (2026-10-30) : ce qui est à reverser à Stéphanie pour la tiny house
  # n'apparaissait que sur la fiche du partage.
  describe "partages de revenus" do
    let!(:reversements) do
      build_general_account(code: GeneralAccount::REVENUE_SHARE_CODE, name: "Reversements", klass: 6, nature: "expense")
    end
    let(:agreement) { build_agreement(build_tiny_house, beneficiary_name: "Stéphanie") }

    def releve
      build_tiny_booking(agreement.lodging, from: Date.new(2026, 1, 10), price_cents: 50_000)
      statement = RevenueShares::Generate.new(agreement: agreement, period_from: Date.new(2026, 1, 1)).run!
      RevenueShares::Issue.new(statement: statement).run!
    end

    it "liste un relevé émis, avec l'IBAN de l'accord et sa référence en communication" do
      statement = releve

      get finance_payables_path

      expect(rows.sole).to include("beneficiary" => "Stéphanie", "communication" => statement.reference,
                                   "iban" => "BE68539007547034", "remainingCents" => 25_000)
      expect(rows.sole["label"]).to include("Partage de revenus Tiny house")
      expect(Finance::PayableQueue.new(legal_entity: entity).rows).to include(statement)
    end

    it "n'y met pas un brouillon" do
      build_tiny_booking(agreement.lodging, from: Date.new(2026, 1, 10), price_cents: 50_000)
      RevenueShares::Generate.new(agreement: agreement, period_from: Date.new(2026, 1, 1)).run!

      expect(Finance::PayableQueue.new.rows.grep(RevenueShareStatement)).to be_empty
    end

    it "n'y garde pas un relevé marqué payé" do
      releve.update!(status: "paid", paid_on: Date.current)

      expect(Finance::PayableQueue.new.rows.grep(RevenueShareStatement)).to be_empty
    end
  end

  # Michael (2026-10-30) : « cuisiniers à payer » vivait seul sur l'écran Batch
  # cooking.
  describe "comptes de membres en crédit" do
    let!(:eline) { Human.create!(name: "Eline", iban: "BE62510007547061") }
    let!(:compte) { MemberAccount.for_human!(eline) }

    before do
      compte.account_entries.create!(entry_date: Date.current, kind: "cook_fee", flow: "meal",
                                     label: "Batch cooking", amount_cents: -2_485)
    end

    it "liste le cuisinier à payer, à la Fondation, avec le poste payé en communication" do
      get finance_payables_path

      expect(rows.sole).to include("beneficiary" => "Eline", "iban" => "BE62510007547061", "communication" => "Repas",
                                   "remainingCents" => 2_485, "url" => finance_account_path(compte))
      expect(Finance::PayableQueue.new(legal_entity: entity).rows.map(&:payable_reference)).to include("Eline")
    end

    it "sort de la file d'une autre structure" do
      srl = build_legal_entity(name: "Les 4 Sources SRL", form: "srl")

      expect(Finance::PayableQueue.new(legal_entity: srl).rows).to be_empty
    end

    it "quitte la file quand le compte n'est plus créditeur" do
      compte.account_entries.create!(entry_date: Date.current, kind: "payout", flow: "meal",
                                     label: "Virement", amount_cents: 2_485)

      expect(Finance::PayableQueue.new.rows).to be_empty
    end
  end

  # Michael (2026-11-05) : cocher des factures validées et générer le fichier
  # pain.001 que Triodos Internet Banking importe.
  describe "fichier de virements SEPA" do
    let!(:triodos) do
      build_cash_account(entity, build_general_account(code: "550000", name: "Triodos"), name: "Fondation — Triodos")
        .tap { |a| a.update!(iban: "BE91523000000176") }
    end

    it "ne propose les cases qu'une structure choisie" do
      facture

      get finance_payables_path

      expect(inertia.props).to include(sepa: nil, entityName: nil)
    end

    it "coche une case par dette exploitable et dit pourquoi les autres n'y sont pas" do
      ok = facture(number: "OK-1")
      facture(number: "SANS-IBAN", tiers: sans_compte)

      get finance_payables_path(legal_entity_id: entity.id)

      expect(rows.size).to eq(2)
      expect(rows.select { |row| row["problem"].nil? }.map { |row| row["key"] }).to eq(["PurchaseInvoice:#{ok.id}"])
      expect(rows.filter_map { |row| row["problem"] }.sole).to start_with("Pas d'IBAN")
      expect(inertia.props[:sepa]["accounts"].sole["label"]).to include("BE91 5230 0000 0176")
    end

    it "signale une structure sans compte bancaire avec IBAN" do
      triodos.update_column(:iban, nil)
      facture

      get finance_payables_path(legal_entity_id: entity.id)

      expect(inertia.props).to include(sepa: nil, entityName: "Fondation Les 4 Sources")
    end

    it "télécharge le fichier des dettes cochées, sans les marquer payées" do
      a = facture(number: "F-A", total: 12_000)
      facture(number: "F-B", total: 3_000)

      post finance_payables_sepa_path, params: { legal_entity_id: entity.id, cash_account_id: triodos.id,
                                                 execution_date: Date.current.iso8601, payables: ["PurchaseInvoice:#{a.id}"] }

      expect(response).to have_http_status(:ok)
      expect(response.media_type).to eq("application/xml")
      expect(response.headers["Content-Disposition"]).to include("attachment", "virements-fondation-les-4-sources")
      doc = Nokogiri::XML(response.body).tap(&:remove_namespaces!)
      expect(doc.xpath("//CdtTrfTxInf").size).to eq(1)
      expect(doc.at("InstdAmt").text).to eq("120.00")
      expect(a.reload.status).to eq("to_pay")
    end

    it "revient sur l'écran avec la raison quand rien n'est exploitable" do
      b = facture(tiers: sans_compte)

      post finance_payables_sepa_path, params: { legal_entity_id: entity.id, cash_account_id: triodos.id,
                                                 payables: ["PurchaseInvoice:#{b.id}"] }

      expect(response).to redirect_to(finance_payables_path(legal_entity_id: entity.id))
      expect(flash[:alert]).to include("Pas d'IBAN")
    end

    it "exige une structure" do
      post finance_payables_sepa_path, params: { payables: [] }

      expect(response).to redirect_to(finance_payables_path)
      expect(flash[:alert]).to include("structure")
    end
  end
end
