require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Les bons cadeaux dans le connecteur Claude (Michael, 2026-11-29, lot 2) :
# retrouver un bon, puis payer un séjour avec, aperçu d'abord.
RSpec.describe Mcp::Server, "bons cadeaux" do
  include FinanceBuilders

  let(:user) { User.create!(email: "michael@example.com", password: "secret123456") }
  let(:server) { described_class.new(user: user) }

  let!(:entity) { build_legal_entity(name: GiftVouchers::Redeem::LEGAL_ENTITY) }
  let!(:exercice) { build_fiscal_year(entity, year: Date.current.year) }
  let!(:passif) { build_general_account(code: "489100", name: "Bons cadeaux à honorer", klass: 4, nature: "liability") }
  let!(:hebergement) { build_general_account(code: "700000", name: "Hébergement", klass: 7, nature: "revenue") }
  let!(:repas) { build_general_account(code: "700200", name: "Repas", klass: 7, nature: "revenue") }
  let(:customer) { Customer.create!(first_name: "Léa", last_name: "Martin", email: "lea@example.test") }
  let(:stay) { Stay.create!(customer: customer, arrival_date: Date.current + 30, departure_date: Date.current + 32) }
  let!(:bon) do
    GiftVoucher.create!(amount_cents: 150_00, buyer_name: "Camille Dupont", buyer_email: "camille@example.test",
                        recipient_name: "Léa").tap(&:mark_paid!)
  end

  before do
    RevenueMapping.create!(category: "lodging", general_account: hebergement)
    RevenueMapping.create!(category: "meals", general_account: repas)
    stay.update_columns(total_amount_cents: 300_00)
    allow_any_instance_of(Stay).to receive(:gift_voucher_eligible_cents).and_return(200_00)
    quote = instance_double(PricingModel::Quote, lodging_only_cents: 200_00, extra_lodging_cents: 0, spaces_cents: 0, meals_cents: 100_00,
                                                 camping_cents: 0, van_cents: 0, terrace_cents: 0, hamac_cents: 0,
                                                 experiences_cents: 0)
    allow(Stays::DraftReconstructor).to receive(:priced).and_return(:draft)
    allow(PricingModel).to receive(:quote).with(:draft).and_return(quote)
  end

  def outil(name, arguments)
    server.handle({ "jsonrpc" => "2.0", "id" => 1, "method" => "tools/call",
                    "params" => { "name" => name, "arguments" => arguments } })[:result]
  end

  def texte(result) = result[:content].first[:text]
  def code_de(result) = texte(result)[/confirmation: "([^"]+)"/, 1]

  it "retrouve un bon par son code tapé n'importe comment, ou par le nom de l'acheteuse" do
    fiche = texte(outil("bons_cadeaux", { "recherche" => bon.code.downcase.delete("-") }))
    expect(fiche).to include(bon.code, "Valable", "reste à utiliser : 150 €", "Pas encore utilisé")

    expect(texte(outil("bons_cadeaux", { "recherche" => "dupont" }))).to include(bon.code, "pour Léa")
    expect(texte(outil("bons_cadeaux", {}))).to include("encore à honorer", bon.code)
  end

  it "montre l'aperçu sans rien écrire, puis paie le séjour avec le bon, hors repas" do
    arguments = { "code" => bon.code, "sejour" => stay.id, "montant" => "120" }
    apercu = outil("utiliser_bon_cadeau", arguments)

    expect(apercu[:isError]).to be(false), texte(apercu)
    expect(texte(apercu)).to include("APERÇU", "120,00 €", "au plus 150,00 €", "700000 120,00 €", "bon à 30,00 €")
    expect(GiftVoucherRedemption.count).to eq(0)
    expect(JournalEntry.count).to eq(0)

    resultat = outil("utiliser_bon_cadeau", arguments.merge("confirmation" => code_de(apercu)))
    expect(resultat[:isError]).to be(false), texte(resultat)
    expect(bon.reload.balance_cents).to eq(30_00)
    expect(stay.payments.last).to have_attributes(payment_method: "gift_voucher", amount_cents: 120_00)

    expect(texte(outil("bons_cadeaux", { "recherche" => bon.code }))).to include("120,00 € sur séjour ##{stay.id}")
  end

  it "refuse un bon qui n'est pas encore payé" do
    attente = GiftVoucher.create!(amount_cents: 50_00, buyer_name: "Jo", buyer_email: "jo@example.test")

    resultat = outil("utiliser_bon_cadeau", { "code" => attente.code, "sejour" => stay.id })
    expect(resultat[:isError]).to be(true)
    expect(texte(resultat)).to include("pas utilisable")
  end
end
