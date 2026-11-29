require "rails_helper"

# Page publique d'achat d'un bon cadeau (Michael, 2026-11-29), au tutoiement.
RSpec.describe "Bons cadeaux (public)", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  before do
    allow(StripeService.instance).to receive(:create_checkout_session)
      .and_return(OpenStruct.new(url: "https://checkout.stripe.test/bon"))
  end

  let(:valid_params) do
    { gift_voucher: { amount_choice: "100", buyer_name: "Camille Martin", buyer_email: "camille@example.com",
                      recipient_name: "Léa", message: "Joyeux Noël !" } }
  end

  it "affiche la page d'achat, au tutoiement, sans compte" do
    get "/bons-cadeaux"

    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Offre un temps aux 4 Sources")
    expect(response.body).to include("Tes coordonnées")
    expect(response.body).to include("Payer et recevoir le bon")
  end

  it "montre l'aperçu vivant du bon à côté du formulaire" do
    get "/bons-cadeaux"

    expect(response.body).to include('data-controller="public--gift-preview"', "Aperçu de ton bon", "gvp-bow")
  end

  it "fait neiger sur la photo du 1er décembre au 6 janvier seulement" do
    travel_to(Date.new(2026, 12, 24)) { get "/bons-cadeaux" }
    expect(response.body).to include("gvp-snow")

    travel_to(Date.new(2027, 1, 7)) { get "/bons-cadeaux" }
    expect(response.body).not_to include("gvp-snow")
  end

  it "crée le bon et part sur Stripe" do
    expect { post "/bons-cadeaux", params: valid_params }.to change(GiftVoucher, :count).by(1)

    expect(response).to redirect_to("https://checkout.stripe.test/bon")
    bon = GiftVoucher.last
    expect(bon.amount_cents).to eq(100_00)
    expect(bon.recipient_name).to eq("Léa")
  end

  it "programme l'envoi à la personne quand la case est cochée" do
    post "/bons-cadeaux", params: valid_params.deep_merge(
      gift_voucher: { send_to_recipient: "1", recipient_email: "lea@example.com", send_on: (Date.current + 10).iso8601 }
    )

    expect(GiftVoucher.last).to have_attributes(recipient_email: "lea@example.com", send_on: Date.current + 10)
  end

  it "ignore l'email de la personne quand la case n'est pas cochée" do
    post "/bons-cadeaux", params: valid_params.deep_merge(
      gift_voucher: { send_to_recipient: "0", recipient_email: "lea@example.com", send_on: (Date.current + 10).iso8601 }
    )

    expect(GiftVoucher.last).to have_attributes(recipient_email: nil, send_on: nil)
  end

  it "accepte un autre montant, en euros" do
    post "/bons-cadeaux", params: valid_params.deep_merge(gift_voucher: { amount_choice: "other", custom_amount: "75,50" })

    expect(GiftVoucher.last.amount_cents).to eq(75_50)
  end

  it "refuse un montant sous le minimum et réaffiche le formulaire" do
    post "/bons-cadeaux", params: valid_params.deep_merge(gift_voucher: { amount_choice: "other", custom_amount: "5" })

    expect(response).to have_http_status(:unprocessable_entity)
    expect(response.body).to include("Vérifie le formulaire")
    expect(GiftVoucher.count).to eq(0)
  end

  it "fait patienter au retour de Stripe tant que le paiement n'est pas confirmé" do
    bon = GiftVoucher.create!(amount_cents: 50_00, buyer_name: "Camille", buyer_email: "camille@example.com")

    get "/bons-cadeaux/#{bon.token}/merci"

    expect(response.body).to include("On confirme ton paiement")
    expect(response.body).to include('data-controller="public--reload"')
  end

  it "montre le lien du bon une fois payé" do
    bon = GiftVoucher.create!(amount_cents: 50_00, buyer_name: "Camille", buyer_email: "camille@example.com")
    bon.mark_paid!

    get "/bons-cadeaux/#{bon.token}/merci"

    expect(response.body).to include("ton bon cadeau est prêt")
    expect(response.body).to include("/bon-cadeau/#{bon.token}")
  end

  it "rend le bon à imprimer, payé seulement" do
    bon = GiftVoucher.create!(amount_cents: 50_00, buyer_name: "Camille", buyer_email: "camille@example.com",
                              recipient_name: "Léa", message: "Pour souffler un peu")

    get "/bon-cadeau/#{bon.token}"
    expect(response).to have_http_status(:not_found)
    expect(response.body).not_to include(bon.code)

    bon.mark_paid!
    get "/bon-cadeau/#{bon.token}"
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(bon.code)
    expect(response.body).to include("Pour Léa")
    expect(response.body).to include("Pour souffler un peu")
  end

  it "répond 404 pour un jeton inconnu" do
    get "/bon-cadeau/inconnu"

    expect(response).to have_http_status(:not_found)
  end
end
