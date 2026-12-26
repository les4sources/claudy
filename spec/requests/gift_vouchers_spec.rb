require "rails_helper"

# Bons cadeaux, côté équipe : liste, vente à l'accueil, virement reçu,
# annulation.
RSpec.describe "Bons cadeaux (admin)", type: :request, queue_adapter: :test do
  include Devise::Test::IntegrationHelpers
  include ActiveJob::TestHelper

  let(:user) { User.create!(email: "accueil@les4sources.be", password: "password123") }

  before { sign_in user }

  it "liste les bons avec ce qui reste à honorer" do
    payé = GiftVoucher.create!(amount_cents: 100_00, buyer_name: "Camille", buyer_email: "camille@example.com")
    payé.mark_paid!
    GiftVoucher.create!(amount_cents: 50_00, buyer_name: "Abandon", buyer_email: "abandon@example.com")

    get gift_vouchers_path

    expect_inertia.to render_component("gift_vouchers/index")
    expect(inertia.props).to include("outstandingCents" => 100_00, "activeCount" => 1, "pendingCount" => 1)
    expect(inertia.props[:vouchers].pluck("code", "status")).to include([payé.code, { "kind" => "ok", "label" => "Valable" }])
  end

  it "montre sur la fiche à quoi le bon a servi" do
    bon = GiftVoucher.create!(amount_cents: 100_00, buyer_name: "Camille", buyer_email: "camille@example.com")
    bon.mark_paid!
    pack = CoworkingPack.create!(customer: Customer.create!(first_name: "Ana", email: "ana@example.com"), days_total: 5, payment_method: "card")
    GiftVoucherRedemption.new(gift_voucher: bon, coworking_pack: pack, amount_cents: 30_00, redeemed_on: Date.current).save!(validate: false)

    get gift_voucher_path(bon)

    expect_inertia.to render_component("gift_vouchers/show")
    expect(inertia.props[:voucher]).to include("amountCents" => 100_00, "balanceCents" => 70_00)
    expect(inertia.props[:redemptions].sole).to include("amount" => "30 €", "url" => coworking_pack_path(pack), "stay" => false)
    expect(inertia.props[:urls]).to include("markPaid" => nil, "print" => public_gift_voucher_path(bon.token))
  end

  it "vend un bon payé en liquide : valable tout de suite et envoyé par email" do
    expect {
      post gift_vouchers_path, params: { gift_voucher: { amount_euros: "80", buyer_name: "Jo", buyer_email: "jo@example.com",
                                                         payment_method: "cash", paid_now: "1" } }
    }.to have_enqueued_mail(GiftVoucherMailer, :purchased)

    bon = GiftVoucher.last
    expect(bon.amount_cents).to eq(80_00)
    expect(bon.sale_channel).to eq("desk")
    expect(bon).to be_paid
    expect(response).to redirect_to(gift_voucher_path(bon))
  end

  it "laisse un bon payé par virement en attente, puis le marque reçu" do
    post gift_vouchers_path, params: { gift_voucher: { amount_euros: "60", buyer_name: "Jo", buyer_email: "jo@example.com",
                                                       payment_method: "bank_transfer", paid_now: "0" } }
    bon = GiftVoucher.last
    expect(bon).not_to be_paid

    expect { patch mark_paid_gift_voucher_path(bon) }.to have_enqueued_mail(GiftVoucherMailer, :purchased)
    expect(bon.reload).to be_paid
  end

  it "refuse la carte pour une vente à l'accueil" do
    post gift_vouchers_path, params: { gift_voucher: { amount_euros: "60", buyer_name: "Jo", buyer_email: "jo@example.com",
                                                       payment_method: "card", paid_now: "1" } }

    expect(response).to redirect_to(new_gift_voucher_path)
    follow_redirect!
    expect(inertia.props[:errors]).to include("paymentMethod")
    expect(GiftVoucher.count).to eq(0)
  end

  it "annule un bon" do
    bon = GiftVoucher.create!(amount_cents: 50_00, buyer_name: "Camille", buyer_email: "camille@example.com")

    delete gift_voucher_path(bon)

    expect(GiftVoucher.find_by(id: bon.id)).to be_nil
    expect(GiftVoucher.unscoped.find(bon.id).status).to eq("canceled")
  end
end
