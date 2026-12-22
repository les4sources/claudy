require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Payer avec un bon cadeau (Michael, 2026-11-29, lot 2) : un paiement sur le
# séjour, une utilisation qui fait baisser le solde du bon, et une écriture qui
# solde la dette du bon (489100) contre les recettes, sans jamais les repas.
RSpec.describe GiftVouchers::Redeem do
  include FinanceBuilders

  let!(:entity) { build_legal_entity(name: GiftVouchers::Redeem::LEGAL_ENTITY) }
  let!(:exercice) { build_fiscal_year(entity, year: Date.current.year) }
  let!(:passif) { build_general_account(code: "489100", name: "Bons cadeaux à honorer", klass: 4, nature: "liability") }
  let!(:hebergement) { build_general_account(code: "700000", name: "Hébergement", klass: 7, nature: "revenue") }
  let!(:salles) { build_general_account(code: "700100", name: "Salles", klass: 7, nature: "revenue") }
  let!(:repas) { build_general_account(code: "700200", name: "Repas", klass: 7, nature: "revenue") }
  let(:customer) { Customer.create!(first_name: "Léa", last_name: "Martin", email: "lea@example.test") }
  let(:stay) do
    Stay.create!(customer: customer, arrival_date: Date.current + 30, departure_date: Date.current + 32)
  end
  let(:voucher) do
    GiftVoucher.create!(amount_cents: 150_00, buyer_name: "Camille", buyer_email: "camille@example.test").tap(&:mark_paid!)
  end

  before do
    RevenueMapping.create!(category: "lodging", general_account: hebergement)
    RevenueMapping.create!(category: "spaces", general_account: salles)
    RevenueMapping.create!(category: "meals", general_account: repas)
    # Un séjour à 300 € dont 100 € de repas : le bon ne peut payer que 200 €.
    stay.update_columns(total_amount_cents: 300_00)
    allow(stay).to receive(:gift_voucher_eligible_cents).and_return(200_00)
    quote = instance_double(PricingModel::Quote, lodging_only_cents: 200_00, extra_lodging_cents: 0, spaces_cents: 0, meals_cents: 100_00,
                                                 camping_cents: 0, van_cents: 0, terrace_cents: 0, hamac_cents: 0,
                                                 experiences_cents: 0)
    allow(Stays::DraftReconstructor).to receive(:priced).and_return(:draft)
    allow(PricingModel).to receive(:quote).with(:draft).and_return(quote)
  end

  it "paie le séjour, baisse le solde du bon et passe l'écriture 489100 → recettes, sans les repas" do
    service = described_class.new(voucher: voucher, stay: stay, amount_cents: 120_00)

    expect(service.run).to be_truthy
    utilisation = service.redemption

    paiement = Payment.find(utilisation.payment_id)
    expect(paiement).to have_attributes(stay_id: stay.id, amount_cents: 120_00, payment_method: "gift_voucher", status: "paid")
    expect(voucher.reload.balance_cents).to eq(30_00)
    expect(stay.reload.amount_paid_cents).to eq(120_00)

    ecriture = utilisation.journal_entry
    expect(ecriture).to have_attributes(journal: "misc", legal_entity_id: entity.id)
    lignes = ecriture.journal_lines.map { |l| [l.general_account.code, l.debit_cents, l.credit_cents] }
    expect(lignes).to contain_exactly(["489100", 120_00, 0], ["700000", 0, 120_00])
    expect(utilisation.ventilation).to eq("lodging" => 120_00)
  end

  it "prend tout ce que le bon peut payer quand le montant est vide, plafonné hors repas" do
    gros_bon = GiftVoucher.create!(amount_cents: 500_00, buyer_name: "Camille", buyer_email: "camille@example.test")
    gros_bon.mark_paid!

    service = described_class.new(voucher: gros_bon, stay: stay)

    expect(service.run).to be_truthy
    expect(service.redemption.amount_cents).to eq(200_00)
    expect(gros_bon.reload.balance_cents).to eq(300_00)
  end

  it "refuse plus que ce que le séjour permet, un bon non payé ou expiré" do
    expect(described_class.new(voucher: voucher, stay: stay, amount_cents: 151_00).run).to be(false)

    non_paye = GiftVoucher.create!(amount_cents: 50_00, buyer_name: "A", buyer_email: "a@example.test")
    refus = described_class.new(voucher: non_paye, stay: stay)
    expect(refus.run).to be(false)
    expect(refus.error_message).to include("paiement en attente")

    voucher.update_columns(expires_on: Date.yesterday)
    expect(described_class.new(voucher: voucher, stay: stay).run).to be(false)
    expect(GiftVoucherRedemption.count).to eq(0)
    expect(Payment.count).to eq(0)
  end

  it "ne laisse rien derrière lui si l'écriture échoue (pas d'exercice ouvert)" do
    exercice.destroy!

    expect(described_class.new(voucher: voucher, stay: stay, amount_cents: 50_00).run).to be(false)
    expect(GiftVoucherRedemption.count).to eq(0)
    expect(Payment.count).to eq(0)
    expect(voucher.reload.balance_cents).to eq(150_00)
  end

  it "répartit l'argent reçu ensuite sur ce que le bon n'a pas payé (les repas)" do
    described_class.new(voucher: voucher, stay: stay, amount_cents: 150_00).run!

    lignes = Finance::VentilateStay.new(stay: stay.reload, amount_cents: 150_00).run!

    expect(lignes.map { |l| [l.category, l.amount_cents] }).to contain_exactly(["lodging", 50_00], ["meals", 100_00])
  end

  it "s'annule : paiement retiré, écriture contre-passée, montant rendu au bon" do
    utilisation = described_class.new(voucher: voucher, stay: stay, amount_cents: 100_00).run!

    expect(GiftVouchers::CancelRedemption.new(redemption: utilisation).run).to be(true)

    expect(voucher.reload.balance_cents).to eq(150_00)
    expect(Payment.find_by(id: utilisation.payment_id)).to be_nil
    expect(JournalEntry.where(reversal_of_id: utilisation.journal_entry_id)).to exist
    expect(stay.reload.amount_paid_cents).to eq(0)
  end

  it "paie un pack de coworking, au compte des salles" do
    pack = CoworkingPack.create!(customer: customer, days_total: 5, price_cents: 100_00, payment_method: "bank_transfer")
    Payment.create!(coworking_pack: pack, amount_cents: 100_00, payment_method: "bank_transfer", status: "pending")

    utilisation = described_class.new(voucher: voucher, coworking_pack: pack).run!

    expect(utilisation.amount_cents).to eq(100_00)
    expect(pack.reload).to be_paid
    expect(pack.payments.pending).to be_empty
    expect(utilisation.journal_entry.journal_lines.map { |l| l.general_account.code }).to contain_exactly("489100", "700100")
  end
end
