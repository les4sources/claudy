require "rails_helper"

RSpec.describe GiftVoucherMailer do
  it "envoie le bon au tutoiement, avec son code et son lien" do
    voucher = GiftVoucher.create!(amount_cents: 75_00, buyer_name: "Camille Martin", buyer_email: "camille@example.com",
                                  recipient_name: "Léa")
    voucher.mark_paid!(at: Time.zone.local(2026, 12, 3, 9))

    mail = described_class.purchased(voucher)
    body = mail.html_part.body.decoded

    expect(mail.to).to eq(["camille@example.com"])
    expect(mail.subject).to eq("Ton bon cadeau pour Léa est prêt · Les 4 Sources")
    expect(body).to include("Bonjour Camille,")
    expect(body).to include(voucher.code)
    expect(body).to include("/bon-cadeau/#{voucher.token}")
    expect(body).to include("75 €")
    expect(body).not_to match(/\bvous\b|\bvotre\b/i)
  end
end
