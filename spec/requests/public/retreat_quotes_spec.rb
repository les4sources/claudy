require "rails_helper"

# Le devis PDF d'une mise au vert, au lieu de la demande (Michael, 2026-12-22).
RSpec.describe "Devis des mises au vert", type: :request do
  include ActiveSupport::Testing::TimeHelpers
  include ActiveJob::TestHelper

  before do
    travel_to Time.zone.local(2026, 12, 22, 10)
    Public::RetreatsController::RATE_LIMIT_STORE.clear
  end

  let!(:hulotte) do
    Lodging.create!(name: "La Hulotte", price_night_cents: 40_000).tap { |lodging| lodging.rooms << Room.create!(name: "H1", level: 0) }
  end
  let!(:petite_salle) { Space.create!(name: "Petite Salle", code: "SAU") }
  let!(:donkeys) { Experience.create!(name: "Rencontre avec le troupeau d'ânes", fixed_price_cents: 12_000) }
  let!(:disc) { Experience.create!(name: "Découverte du disc-golf", price_cents: 1_000, minimum_price_cents: 5_000) }

  let(:choices) do
    {
      formula: "r24", mode: "exact", arrival: "2027-03-10", people: 14, sleepers: 13, lodgingId: hulotte.id, hall: "petite_salle",
      slots: { "0" => %w[soir jour], "1" => %w[jour] }, donkeys: true, donkeysDay: 1, donkeysPeople: 12, disc: true, discPeople: 14,
      organization: "Pépinière & <Co>", firstName: "Camille", lastName: "Dubois", email: "camille@example.com",
      phone: "+32 470 12 34 56", project: "Préparer l'AG"
    }
  end

  def save_quote(**changes) = post(public_retreat_quotes_path, params: { choices: choices.merge(changes) }, as: :json)
  def last_quote = RetreatQuote.order(:id).last

  def pdf_text
    get public_retreat_quote_document_path(last_quote, format: :pdf)
    expect(response.media_type).to eq("application/pdf")
    reader = PDF::Reader.new(StringIO.new(response.body))
    [reader.pages.map(&:text).join("\n").squish, reader.page_count]
  end

  it "enregistre un devis numéroté, sans séjour ni date bloquée" do
    expect { 2.times { save_quote } }.not_to change(Stay, :count)
    expect(RetreatQuote.order(:id).pluck(:number)).to eq(%w[MV-2026-001 MV-2026-002])
    expect(last_quote).to have_attributes(issued_on: Date.new(2026, 12, 22), valid_until: Date.new(2027, 1, 21))
    expect(response).to redirect_to(public_retreat_quote_document_path(last_quote))

    follow_redirect!
    expect_inertia.to render_component("public/retreats/quote")
    expect(inertia.props[:number]).to eq("MV-2026-002")
  end

  it "écrit un PDF complet, dont les lignes font le total du formulaire" do
    post public_retreat_quote_path, params: { choices: choices }, as: :json
    total = response.parsed_body["totalCents"]
    save_quote
    expect(last_quote.document["total_cents"]).to eq(total)
    expect(last_quote.document["lines"].sum { |line| line["amount_cents"] }).to eq(total)
    expect(last_quote.document["lines"]).to all(satisfy { |line| line["quantity"] * line["unit_cents"] == line["amount_cents"] })

    text, pages = pdf_text
    expect(pages).to eq(1)
    expect(text).to include(
      "MV-2026-001", "Les 4 Sources, fondation privée", "BE 0508.977.707", "Fonds d'Ahinvaux 1", "Pépinière & <Co>", "Camille Dubois",
      "22 décembre 2026", "21 janvier 2027", "Du mercredi 10 mars 2027 au jeudi 11 mars 2027", "La Hulotte", "14 personnes", "TVA 0 %",
      "fin d'après-midi et soirée", "tisanes en libre-service", "Acompte", "Annulation", "Bon pour accord"
    )
    expect(text).not_to match(/\b(tu|ton|ta|tes)\b/i)
  end

  it "met l'adresse et le numéro de TVA de facturation" do
    allow(Vies::Client).to receive(:new).and_return(instance_double(Vies::Client, check: Vies::Client::Result.new(status: :valid, name: nil)))
    save_quote(invoiceRequested: true, billingName: "Pépinière SRL", billingVat: "0867.485.747", billingAddress: "Rue du Test 3",
               billingZip: "5000", billingCity: "Namur", billingCountry: "BE")
    expect(pdf_text.first).to include("Pépinière SRL", "BE0867485747", "Rue du Test 3", "5000 Namur")
  end

  it "écrit une journée et des dates à convenir" do
    save_quote(formula: "jour", mode: "flexible", arrival: nil, months: %w[2027-04 2027-05], sleepers: 0, lodgingId: nil, donkeysDay: 0)
    expect(pdf_text.first).to include("Dates à convenir, en avril 2027 ou mai 2027", "estimation", "50 % de la salle")
  end

  it "l'envoie au client, PDF joint, au vouvoiement" do
    perform_enqueued_jobs { save_quote }

    mail = ActionMailer::Base.deliveries.find { |delivery| delivery.to == ["camille@example.com"] }
    expect(mail.subject).to include("MV-2026-001")
    expect(mail.attachments.map(&:filename)).to eq(["devis-MV-2026-001-les-4-sources.pdf"])
    expect(mail.bcc).to eq(["sejours@les4sources.be"])
    expect(mail.text_part.decoded).to include("/reservation/mise-au-vert/devis/#{last_quote.token}")
    expect(mail.text_part.decoded).not_to match(/\b(tu|ton|ta|tes)\b/i)
  end

  it "rouvre le formulaire rempli, puis rattache la demande au devis" do
    save_quote
    quote = last_quote
    get public_retreat_path(devis: quote.token)
    expect(inertia.props[:saved].to_h.deep_stringify_keys["choices"]).to include("organization" => "Pépinière & <Co>", "arrival" => "2027-03-10")

    post public_retreat_path, params: { choices: choices.merge(quote: quote.token) }, as: :json
    expect(quote.reload.stay).to eq(Stay.last)
    expect(Stay.last.internal_notes.to_plain_text).to include("Fait suite au devis MV-2026-001")
  end

  it "refuse comme la demande, et ne montre rien sans le bon lien" do
    expect { save_quote(email: "camille") }.not_to change(RetreatQuote, :count)
    follow_redirect!
    expect(inertia.props[:errors].to_h.symbolize_keys).to have_key(:email)

    get public_retreat_quote_document_path("inconnu")
    expect(response).to have_http_status(:not_found)
  end
end
