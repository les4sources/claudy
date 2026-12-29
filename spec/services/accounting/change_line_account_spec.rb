require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Changer le compte d'une ligne depuis le grand livre (Michael, 2026-12-29).
RSpec.describe Accounting::ChangeLineAccount do
  include FinanceBuilders

  let(:user) { User.create!(email: "compta@les4sources.be", password: "password123") }
  let!(:entity) { build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:year) { build_fiscal_year(entity) }
  let!(:banque) { build_general_account(code: "550000", name: "Banque") }
  let!(:attente) { build_general_account(code: "499000", name: "Attente", klass: 4) }
  let!(:fournisseurs) { build_general_account(code: "440000", name: "Fournisseurs", klass: 4, nature: "liability") }
  let!(:buffets) { build_general_account(code: "601100", name: "Achats buffets", klass: 6, nature: "expense") }
  let!(:energie) { build_general_account(code: "612000", name: "Énergie", klass: 6, nature: "expense") }
  let!(:hebergement) { build_general_account(code: "700000", name: "Hébergement", klass: 7, nature: "revenue") }
  let!(:triodos) { build_cash_account(entity, banque, name: "Triodos") }
  let!(:bio) { ThirdParty.create!(name: "Interbio", kind: "supplier") }

  def ligne(entry, account) = entry.journal_lines.reload.find_by!(general_account: account)
  def changer(line, account) = described_class.new(line: line, account: account, user: user).run!
  def refus(line, account = buffets)
    changer(line, account)
    nil
  rescue described_class::Refused => e
    e.message
  end

  def banque_passee(parts, amount: parts.sum(&:last), document: nil)
    entry = build_cash_entry(triodos, amount_cents: amount, label: "Virement")
    parts.each { |account, cents| allocate(entry, account: account, amount_cents: cents, entity: entity).tap { |a| a.update!(document: document) if document } }
    Accounting::PostCashEntry.new(cash_entry: entry).run!
  end

  def facture(lines, regime: "exempt")
    entity.update!(vat_regime: regime)
    invoice = PurchaseInvoice.new(legal_entity: entity, third_party: bio, number: "F-1", issued_on: Date.new(2026, 10, 15), total_cents: lines.sum { |l| l[:net_cents] * (100 + l[:vat_rate]) / 100 })
    lines.each { |attrs| invoice.purchase_invoice_lines.build(attrs) }
    invoice.save!
    [invoice, Accounting::PostPurchaseInvoice.new(purchase_invoice: invoice).run!]
  end

  it "change la ligne et l'affectation de banque, sans nouvelle écriture, avec une trace" do
    ecriture = banque_passee([[attente, -4_500]])
    line = ligne(ecriture, attente)

    expect { changer(line, buffets) }.not_to change(JournalEntry, :count)

    expect(line.reload).to have_attributes(general_account: buffets, debit_cents: 4_500)
    allocation = ecriture.source.cash_allocations.sole
    expect(allocation.general_account).to eq(buffets)
    expect(ecriture.source.reload).to be_posted
    [line, allocation].each do |record|
      version = record.versions.last
      expect(version.whodunnit).to include("compta@les4sources.be", "compte changé")
      expect(version.reify.general_account_id).to eq(attente.id)
    end
  end

  it "prend la bonne ligne quand deux parts sont identiques" do
    ecriture = banque_passee([[attente, -1_000], [attente, -1_000]])
    seconde = ecriture.journal_lines.where(general_account: attente).order(:id).last

    changer(seconde, buffets)

    expect(ecriture.source.cash_allocations.order(:id).map(&:general_account)).to eq([attente, buffets])
  end

  it "suit la ligne d'une facture d'achat, hors TVA ou TVA comprise" do
    build_general_account(code: "411000", name: "TVA à récupérer", klass: 4)
    # 121 € TVAC (100 HTVA) à côté de 100 € sans TVA : ne pas les confondre.
    lines = [{ general_account: attente, net_cents: 10_000, vat_rate: 21, label: "Vin" }, { general_account: attente, net_cents: 10_000, vat_rate: 0 }]
    invoice, ecriture = facture(lines)
    line = ecriture.journal_lines.find_by!(general_account: attente, debit_cents: 10_000)

    changer(line, buffets)

    expect(invoice.purchase_invoice_lines.order(:id).map(&:general_account)).to eq([attente, buffets])
    # La ligne sans libellé portait le nom de son compte.
    expect(line.reload.label).to eq("601100 Achats buffets")
  end

  it "suit une facture dont la TVA se récupère" do
    build_general_account(code: "411000", name: "TVA à récupérer", klass: 4)
    invoice, ecriture = facture([{ general_account: attente, net_cents: 10_000, vat_rate: 21, label: "Vin" }], regime: "subject")

    changer(ligne(ecriture, attente), buffets)

    expect(invoice.purchase_invoice_lines.reload.sole.general_account).to eq(buffets)
    expect(refus(ecriture.journal_lines.joins(:general_account).find_by!(general_accounts: { code: "411000" }))).to include("Claudy calcule cette ligne")
    expect(refus(ligne(ecriture, fournisseurs))).to include("Claudy calcule cette ligne")
  end

  it "change une opération diverse" do
    od = Accounting::PostManualEntry.new(legal_entity: entity, entry_date: Date.new(2026, 11, 30), label: "Charge", reason: "test", user: user,
                                         lines: [{ account_id: energie.id, debit_cents: 500 }, { account_id: attente.id, credit_cents: 500 }]).run!
    line = ligne(od.journal_entry, energie)

    changer(line, buffets)

    expect(line.reload.general_account).to eq(buffets)
  end

  describe "refuse" do
    let(:ecriture) { banque_passee([[attente, -4_500]]) }
    let(:line) { ligne(ecriture, attente) }

    it "la trésorerie, au départ comme à l'arrivée, et le même compte" do
      expect(refus(ligne(ecriture, banque))).to include("trésorerie")
      expect(refus(line, banque)).to include("viennent des relevés")
      expect(refus(line, attente)).to include("déjà sur ce compte")
      expect(refus(line, nil)).to include("Choisis un compte")
    end

    it "un compte désactivé ou d'affectation du résultat" do
      buffets.update!(active: false)
      expect(refus(line)).to include("désactivé")
      expect(refus(line, build_general_account(code: "693000", klass: 6, nature: "expense"))).to include("affectation du résultat")
    end

    it "un mois arrêté" do
      MonthClosing.create!(period_month: ecriture.entry_date, closed_at: Time.current)
      expect(refus(line)).to include("Juin 2026 est arrêté")
      expect(line.reload.general_account).to eq(attente)
    end

    it "un exercice clôturé" do
      line
      year.update_columns(status: "closed")
      expect(refus(JournalLine.find(line.id))).to include("clôturé")
    end

    it "une écriture contre-passée, et sa contre-passation" do
      miroir = Accounting::ReverseEntry.new(journal_entry: ecriture, entry_date: ecriture.entry_date).run!
      expect(refus(line)).to include("s'annulent")
      expect(refus(ligne(miroir, attente))).to include("s'annulent")
    end

    it "une écriture dans une déclaration TVA déposée" do
      VatReturn.create!(legal_entity: entity, period_start: Date.new(2026, 4, 1), period_end: Date.new(2026, 6, 30), filed_on: Date.new(2026, 7, 20),
                        declared_cents: 0, journal_entry_ids: [ecriture.id])
      expect(refus(line)).to include("déclaration TVA")
    end

    it "une ligne lettrée" do
      lettering = Lettering.create!(legal_entity: entity, general_account: attente, third_party: bio, code: "A")
      line.update_columns(lettering_id: lettering.id)
      expect(refus(JournalLine.find(line.id))).to include("lettrée (A)")
    end

    it "le paiement d'une facture au 440000" do
      invoice, = facture([{ general_account: energie, net_cents: 4_500, vat_rate: 0 }])
      paiement = banque_passee([[fournisseurs, -4_500]], document: invoice)
      expect(refus(ligne(paiement, fournisseurs))).to include("règle une pièce")
    end

    it "un compte qui n'est pas de produit sur une facture de vente" do
      build_general_account(code: "400000", name: "Clients", klass: 4)
      invoice = SalesInvoice.new(legal_entity: entity, third_party: bio, number: "V-1", issued_on: Date.new(2026, 10, 1), total_cents: 5_000, status: "issued", posting_mode: "on_issue")
      invoice.sales_invoice_lines.build(general_account: hebergement, net_cents: 5_000, vat_rate: 0)
      invoice.save!
      vente = ligne(Accounting::PostSalesInvoice.new(sales_invoice: invoice).run!, hebergement)

      expect(refus(vente)).to include("classe 7")
      salles = build_general_account(code: "700100", name: "Salles", klass: 7, nature: "revenue")
      changer(vente, salles)
      expect(invoice.sales_invoice_lines.reload.sole.general_account).to eq(salles)
    end

    it "une écriture calculée par la clôture" do
      ouverture = post_simple_entry(entity: entity, debit_account: attente, credit_account: energie, journal: "opening", source: year)
      expect(refus(ligne(ouverture, attente))).to include("Claudy a calculé cette écriture")
    end
  end
end
