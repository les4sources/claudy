require "rails_helper"
require Rails.root.join("spec/support/stay_sheet_helpers")
require Rails.root.join("spec/support/finance_builders")

# « Payer avec un bon cadeau » depuis la fiche séjour (Michael, 2026-11-29, lot 2).
RSpec.describe "Utiliser un bon cadeau", type: :request do
  include StaySheetHelpers
  include Devise::Test::IntegrationHelpers
  include FinanceBuilders

  let(:user) { User.create!(email: "accueil@les4sources.be", password: "password123") }
  let(:customer) { Customer.create!(first_name: "Léa", last_name: "Martin", email: "lea@example.test") }
  let(:stay) { Stay.create!(customer: customer, arrival_date: Date.current + 30, departure_date: Date.current + 32) }
  let(:voucher) do
    GiftVoucher.create!(amount_cents: 100_00, buyer_name: "Camille", buyer_email: "camille@example.test").tap(&:mark_paid!)
  end

  before do
    sign_in user
    entity = build_legal_entity(name: GiftVouchers::Redeem::LEGAL_ENTITY)
    build_fiscal_year(entity, year: Date.current.year)
    build_general_account(code: "489100", name: "Bons cadeaux à honorer", klass: 4, nature: "liability")
    RevenueMapping.create!(category: "lodging",
                           general_account: build_general_account(code: "700000", name: "Hébergement", klass: 7, nature: "revenue"))
    stay.update_columns(total_amount_cents: 300_00)
  end

  it "retrouve le bon par son code tapé à la main et paie le séjour" do
    post stay_gift_voucher_redemptions_path(stay), params: { redemption: { code: voucher.code.downcase.delete("-"), amount: "60" } }

    expect(response).to redirect_to(stay_path(stay))
    expect(flash[:notice]).to include("Bon #{voucher.code} utilisé", "Il lui reste 40 €")
    expect(stay.reload.amount_paid_cents).to eq(60_00)
  end

  it "dit quand le code n'existe pas" do
    post stay_gift_voucher_redemptions_path(stay), params: { redemption: { code: "4S-ZZZZ-ZZZZ" } }

    expect(flash[:alert]).to include("Aucun bon cadeau")
  end

  it "annule une utilisation et rend le montant au bon" do
    utilisation = GiftVouchers::Redeem.new(voucher: voucher, stay: stay, amount_cents: 30_00).run!

    delete stay_gift_voucher_redemption_path(stay, utilisation)

    expect(flash[:notice]).to include("Utilisation annulée")
    expect(voucher.reload.balance_cents).to eq(100_00)
  end

  it "montre la ligne « Bon » dans les paiements du séjour, sans « Supprimer »" do
    GiftVouchers::Redeem.new(voucher: voucher, stay: stay, amount_cents: 30_00).run!

    payment = sheet_of(stay)["money"]["payments"].sole
    expect(payment["edit"]).to be_nil
    expect(payment["source"]["link"]["label"]).to eq("Bon #{voucher.code}")
    expect(payment["source"]["cancel"]["url"]).to eq(stay_gift_voucher_redemption_path(stay, GiftVoucherRedemption.sole))
  end
end
