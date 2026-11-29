require "rails_helper"

RSpec.describe GiftVouchers::StartOnlinePurchase do
  let(:attributes) { { amount_cents: 150_00, buyer_name: "Camille Martin", buyer_email: "camille@example.com", recipient_name: "Léa" } }

  def run_service(attrs = attributes)
    described_class.new(attributes: attrs, success_url: "https://app.test/bons-cadeaux/TOKEN/merci",
                        cancel_url: "https://app.test/bons-cadeaux")
  end

  it "crée un bon non payé et ouvre une session Stripe rangée en « bon_cadeau », sans Payment" do
    captured = nil
    allow(StripeService.instance).to receive(:create_checkout_session) do |**params|
      captured = params
      OpenStruct.new(url: "https://checkout.stripe.test/bon")
    end

    service = run_service
    expect { expect(service.run).to be(true) }.to change(GiftVoucher, :count).by(1).and change(Payment, :count).by(0)

    bon = service.voucher
    expect(bon).not_to be_paid
    expect(bon.sale_channel).to eq("online")
    expect(service.checkout_url).to eq("https://checkout.stripe.test/bon")
    expect(captured[:client_reference_id]).to eq("bon_cadeau:#{bon.token}")
    expect(captured[:category]).to eq("bon_cadeau")
    expect(captured[:success_url]).to eq("https://app.test/bons-cadeaux/#{bon.token}/merci")
    expect(captured[:item]).to include(amount: 150_00)
    expect(captured[:item]).not_to have_key(:id)
    expect(captured[:customer_email]).to eq("camille@example.com")
  end

  it "ne contacte pas Stripe pour un bon invalide" do
    expect(StripeService.instance).not_to receive(:create_checkout_session)

    service = run_service(attributes.merge(amount_cents: 5_00))

    expect(service.run).to be(false)
    expect(service.voucher.errors[:amount_cents]).to be_present
    expect(GiftVoucher.count).to eq(0)
  end
end
