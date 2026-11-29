require "rails_helper"

# Le webhook `checkout.session.completed` d'un bon cadeau : pas de Payment, le
# bon devient valable et part par email, une seule fois.
RSpec.describe Webhooks::StripeService, queue_adapter: :test do
  include ActiveJob::TestHelper

  let(:voucher) { GiftVoucher.create!(amount_cents: 100_00, buyer_name: "Camille", buyer_email: "camille@example.com") }

  def fake_event(webhook_id:, client_reference_id:, payment_status: "paid")
    object = double("object", id: "cs_#{webhook_id}", payment_intent: "pi_#{webhook_id}")
    allow(object).to receive(:[]).with(:client_reference_id).and_return(client_reference_id)
    allow(object).to receive(:[]).with(:payment_status).and_return(payment_status)
    double("event", id: webhook_id, type: "checkout.session.completed", data: double("data", object: object))
  end

  it "marque le bon payé, fixe sa validité et envoie le bon à l'acheteur" do
    event = fake_event(webhook_id: "evt_bon_1", client_reference_id: GiftVouchers::MarkPaid.client_reference(voucher))

    expect {
      described_class.new(event: event).run!
    }.to have_enqueued_mail(GiftVoucherMailer, :purchased)

    voucher.reload
    expect(voucher).to be_paid
    expect(voucher.expires_on).to eq(Date.current + 2.years)
    expect(voucher.stripe_payment_intent_id).to eq("pi_evt_bon_1")
    expect(voucher.purchase_email_sent_at).to be_present
  end

  it "n'envoie pas deux fois le bon quand Stripe rejoue avec un autre événement" do
    reference = GiftVouchers::MarkPaid.client_reference(voucher)
    described_class.new(event: fake_event(webhook_id: "evt_a", client_reference_id: reference)).run!

    expect {
      described_class.new(event: fake_event(webhook_id: "evt_b", client_reference_id: reference)).run!
    }.not_to have_enqueued_mail(GiftVoucherMailer, :purchased)
  end

  it "attend un paiement asynchrone pas encore réglé" do
    event = fake_event(webhook_id: "evt_async", client_reference_id: GiftVouchers::MarkPaid.client_reference(voucher),
                       payment_status: "unpaid")

    described_class.new(event: event).run!

    expect(voucher.reload).not_to be_paid
  end
end
