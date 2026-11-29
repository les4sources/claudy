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

  it "écrit à la personne qui reçoit le bon, avec le petit mot" do
    voucher = GiftVoucher.create!(amount_cents: 100_00, buyer_name: "Camille Martin", buyer_email: "camille@example.com",
                                  recipient_name: "Léa", recipient_email: "lea@example.com",
                                  message: "Pour souffler un peu au vert.")
    voucher.mark_paid!

    mail = described_class.offered(voucher)
    body = mail.html_part.body.decoded

    expect(mail.to).to eq(["lea@example.com"])
    expect(mail.subject).to eq("Camille t'offre un temps aux 4 Sources")
    expect(body).to include("Bonjour Léa,", "Pour souffler un peu au vert.", voucher.code, "/bon-cadeau/#{voucher.token}")
    expect(body).not_to match(/\bvous\b|\bvotre\b/i)
  end

  it "annonce à l'acheteur la date d'envoi programmée, puis le départ" do
    voucher = GiftVoucher.create!(amount_cents: 100_00, buyer_name: "Camille Martin", buyer_email: "camille@example.com",
                                  recipient_name: "Léa", recipient_email: "lea@example.com", send_on: Date.current + 5)
    voucher.mark_paid!

    expect(described_class.purchased(voucher).html_part.body.decoded)
      .to include("directement à lea@example.com le #{I18n.l(Date.current + 5, format: :long).squish}.")

    delivered = described_class.delivered(voucher)
    expect(delivered.to).to eq(["camille@example.com"])
    expect(delivered.subject).to eq("Ton bon cadeau est parti chez Léa · Les 4 Sources")
  end
end
