require "rails_helper"

# Bons cadeaux (Michael, 2026-11-29) : un montant, un code lisible, deux ans de
# validité à partir du paiement, un statut dérivé.
RSpec.describe GiftVoucher do
  def voucher(**attributes)
    described_class.create!({ amount_cents: 100_00, buyer_name: "Camille Martin", buyer_email: "Camille@Example.com " }.merge(attributes))
  end

  it "naît avec un code lisible et un jeton, non payé" do
    bon = voucher

    expect(bon.code).to match(/\A4S-[A-HJ-NP-Z2-9]{4}-[A-HJ-NP-Z2-9]{4}\z/)
    expect(bon.code).not_to match(/[01OIL]/)
    expect(bon.token.length).to be >= 20
    expect(bon.buyer_email).to eq("camille@example.com")
    expect(bon.status).to eq("pending")
  end

  it "borne le montant entre 20 et 2 000 €" do
    expect(described_class.new(amount_cents: 19_99, buyer_name: "A", buyer_email: "a@example.com")).not_to be_valid
    expect(described_class.new(amount_cents: 2_000_01, buyer_name: "A", buyer_email: "a@example.com")).not_to be_valid
    expect(described_class.new(amount_cents: 20_00, buyer_name: "A", buyer_email: "a@example.com")).to be_valid
  end

  it "exige un acheteur joignable" do
    bon = described_class.new(amount_cents: 50_00, buyer_name: "", buyer_email: "pas-un-email")

    expect(bon).not_to be_valid
    expect(bon.errors[:buyer_name]).to be_present
    expect(bon.errors[:buyer_email]).to be_present
  end

  it "programme l'envoi à la personne : email valable, date ni passée ni à plus d'un an" do
    base = { amount_cents: 50_00, buyer_name: "A", buyer_email: "a@example.com" }

    expect(described_class.new(base.merge(recipient_email: "pas-un-email"))).not_to be_valid
    expect(described_class.new(base.merge(recipient_email: "lea@example.com", send_on: Date.yesterday))).not_to be_valid
    expect(described_class.new(base.merge(recipient_email: "lea@example.com", send_on: Date.current + 13.months))).not_to be_valid

    sans_date = described_class.create!(base.merge(recipient_email: " Lea@Example.com"))
    expect(sans_date).to have_attributes(recipient_email: "lea@example.com", send_on: Date.current)
    expect(described_class.create!(base.merge(send_on: Date.tomorrow)).send_on).to be_nil
  end

  it "dit les erreurs en français, au tutoiement" do
    bon = described_class.new(amount_cents: 50_00, buyer_name: "", buyer_email: "a@example.com")
    bon.valid?

    expect(bon.errors.full_messages).to include("Ton nom est obligatoire")
  end

  it "connaît la saison des fêtes : du 1er décembre au 6 janvier" do
    expect(described_class.festive_season?(Date.new(2026, 12, 1))).to be(true)
    expect(described_class.festive_season?(Date.new(2027, 1, 6))).to be(true)
    expect(described_class.festive_season?(Date.new(2027, 1, 7))).to be(false)
    expect(described_class.festive_season?(Date.new(2026, 11, 30))).to be(false)
  end

  it "devient valable deux ans à partir du paiement, une seule fois" do
    bon = voucher
    paid_at = Time.zone.local(2026, 12, 3, 10)

    expect(bon.mark_paid!(at: paid_at, stripe_payment_intent_id: "pi_1")).to be(true)
    expect(bon.expires_on).to eq(Date.new(2028, 12, 3))
    expect(bon.status(Date.new(2027, 6, 1))).to eq("active")
    expect(bon.status(Date.new(2028, 12, 4))).to eq("expired")

    expect(bon.mark_paid!(at: paid_at + 1.day)).to be(false)
    expect(bon.reload.expires_on).to eq(Date.new(2028, 12, 3))
  end

  it "est annulé une fois supprimé" do
    bon = voucher
    bon.soft_delete!(validate: false)

    expect(described_class.unscoped.find(bon.id).status).to eq("canceled")
  end
end
