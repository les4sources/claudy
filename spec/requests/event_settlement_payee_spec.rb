require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Un organisateur payé via une société, comme pour ses activités (Michael,
# 2026-12-29, initiations soudure).
RSpec.describe "Événements — organisateur payé via une société", type: :request do
  include_context "en décembre 2026"

  include Devise::Test::IntegrationHelpers
  include FinanceBuilders

  let!(:srl) { build_legal_entity(name: "Domaine d'Ahinvaux SRL", form: "srl") }
  let!(:fondation) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:fiscal_year) { build_fiscal_year(fondation) }
  let!(:fee_account) { build_general_account(code: "616000", name: "Rémunérations d'intervenants", klass: 6, nature: "expense") }
  let!(:supplier_account) { build_general_account(code: "440000", name: "Fournisseurs", klass: 4, nature: "liability") }
  let!(:sprl) { ThirdParty.create!(name: "SPRL Domaine d'Ahinvaux", kind: "supplier") }
  let!(:seb) { Human.create!(name: "Sébastien", carrier_payee: sprl) }
  let(:event) do
    Event.create!(name: "Initiation soudure", event_category: EventCategory.create!(name: "Formation"),
                  starts_at_date: Date.current, ends_at_date: Date.current, starts_at: Date.current, ends_at: Date.current,
                  attendees: 3, sales_amount_cents: 24_000, organizer_share_percent: 70)
  end
  let(:line) { event.reload.event_settlement.event_settlement_lines.sole }

  before do
    sign_in User.create!(email: "admin-payee@les4sources.be", password: "password123")
    EventOrganizer.create!(event: event, human: seb, weight: 1)
    EventCost.create!(event: event, label: "Matériel", amount_cents: 1_800, kind: "other")
  end

  def accounts
    get event_path(event, tab: "comptabilite")
    inertia.props[:accounts]["settlement"]
  end

  def shown = accounts["lines"].sole

  def invoice(total: 18_803, third_party: sprl, status: "to_pay")
    PurchaseInvoice.create!(third_party: third_party, legal_entity: fondation, number: "2026-#{SecureRandom.hex(2)}",
                            issued_on: Date.current, total_cents: total, status: status) do |facture|
      facture.purchase_invoice_lines.build(general_account: fee_account, amount_cents: total)
    end
  end

  def settle! = post(event_settlement_path(event))
  def link!(invoice) = post(link_invoice_event_settlement_line_path(event, line), params: { purchase_invoice_id: invoice.id })

  # Ce qu'on doit au tiers et la charge, toutes écritures confondues.
  def balance(account)
    JournalLine.where(general_account: account).sum("credit_cents - debit_cents").to_i
  end

  it "partage les ventes encodées quand aucune recette n'est rattachée" do
    expect(accounts).to include("fromEstimate" => true, "revenueCents" => 24_000, "organizersCents" => 15_540)
    expect(shown).to include("payee" => "SPRL Domaine d'Ahinvaux")
  end

  it "doit la part à la société, dans les comptes de la Fondation" do
    settle!

    expect(line).to have_attributes(third_party: sprl, amount_cents: 15_540, payable_beneficiary: "SPRL Domaine d'Ahinvaux")
    entry = JournalEntry.find_by(source: event.event_settlement)
    expect(entry.legal_entity).to eq(fondation)
    expect(entry.journal_lines.find { |l| l.credit_cents.positive? }.third_party).to eq(sprl)
    expect(Finance::PayableQueue.new.rows).to include(line)
  end

  it "fige la société : changer la fiche ensuite ne déplace pas la dette" do
    settle!
    seb.update!(carrier_payee: nil)
    expect(line.payable_third_party).to eq(sprl)
    expect(shown).to include("payee" => "SPRL Domaine d'Ahinvaux")
  end

  it "paie la personne elle-même sans ce réglage" do
    seb.update!(carrier_payee: nil)
    settle!
    expect(line.payable_third_party.human).to eq(seb)
    expect(shown).to include("payee" => nil, "invoicing" => nil)
  end

  describe "la facture de la société" do
    before { settle! }

    it "porte la charge et la dette : la part quitte « À payer »" do
      facture = invoice
      expect(shown["invoicing"]["choices"].map { |choice| choice["value"] }).to eq([facture.id.to_s])

      link!(facture)

      expect(line.reload).to be_invoiced
      expect(Finance::PayableQueue.new.rows).not_to include(line)
      expect(balance(supplier_account)).to eq(0)
      expect(balance(fee_account)).to eq(0)
      expect(shown).to include("invoicing" => nil, "transfer" => { "kind" => "wait", "label" => "Déjà facturé" })
    end

    it "se détache, et se lie de nouveau" do
      facture = invoice
      link!(facture)
      post unlink_invoice_event_settlement_line_path(event, line)

      expect(line.reload).not_to be_invoiced
      expect(Finance::PayableQueue.new.rows).to include(line)
      expect(balance(supplier_account)).to eq(15_540)

      link!(facture)
      expect(balance(supplier_account)).to eq(0)
    end

    it "règle l'événement quand la facture est payée" do
      facture = invoice
      link!(facture)
      bank = build_cash_account(fondation, build_general_account(code: "550000", name: "Banque"))
      entry = build_cash_entry(bank, amount_cents: -18_803)
      entry.cash_allocations.create!(general_account: supplier_account, amount_cents: -18_803, legal_entity: fondation, document: facture)

      expect(facture.reload).to be_paid
      expect(event.reload.event_settlement).to be_paid
    end

    it "refuse la facture d'un autre, ou trop petite" do
      other = invoice(third_party: ThirdParty.create!(name: "Autre", kind: "supplier"))
      small = invoice(total: 10_000)
      [other, small].each { |facture| link!(facture) }

      expect(line.reload).not_to be_invoiced
      expect(shown["invoicing"]).to be_nil
    end

    it "ne laisse pas un relevé dépasser ce que la facture couvre encore" do
      facture = invoice
      link!(facture)
      expect(facture.reload.fees_room_cents).to eq(18_803 - 15_540)
    end
  end
end
