require "rails_helper"

# Le devis PDF d'un stage, dans sa propre série de numéros (Michael, 2026-12-26).
RSpec.describe "Devis des stages", type: :request do
  include ActiveSupport::Testing::TimeHelpers
  include ActiveJob::TestHelper

  before do
    travel_to Time.zone.local(2026, 12, 26, 10)
    Public::RetreatsController::RATE_LIMIT_STORE.clear
  end

  let!(:grand_duc) do
    Lodging.create!(name: "Le Grand-Duc", price_night_cents: 60_000).tap { |lodging| lodging.rooms << Room.create!(name: "G1", level: 0) }
  end
  let!(:spaces) { { "SAU" => "Petite Salle", "TIL" => "Grande Salle", "CUI" => "Cuisine professionnelle" }.map { |code, name| Space.create!(name: name, code: code) } }
  let!(:donkeys) { Experience.create!(name: "Rencontre avec le troupeau d'ânes", fixed_price_cents: 12_000) }

  let(:choices) do
    {
      type: "Chant, danse, musique", name: "Voix libre", formula: "weekend", mode: "exact", arrival: "2027-04-16",
      people: 26, sleepers: 20, campers: 4, lodgingId: grand_duc.id, hall: "deux_salles", donkeys: true, donkeysDay: 1,
      linen: true, linenSingle: 6, linenDouble: 2, firstName: "Camille", lastName: "Dubois", email: "camille@example.com", phone: "+32 470 12 34 56"
    }
  end

  def save_quote(**changes) = post(public_workshop_quotes_path, params: { choices: choices.merge(changes) }, as: :json)
  def last_quote = RetreatQuote.order(:id).last

  def pdf_text
    get public_workshop_quote_document_path(last_quote, format: :pdf)
    expect(response.media_type).to eq("application/pdf")
    PDF::Reader.new(StringIO.new(response.body)).pages.map(&:text).join("\n").squish
  end

  it "numérote sa propre série, sans séjour" do
    expect { 2.times { save_quote } }.not_to change(Stay, :count)
    expect(RetreatQuote.order(:id).pluck(:number, :kind)).to eq([%w[ST-2026-001 workshop], %w[ST-2026-002 workshop]])
    expect(response).to redirect_to(public_workshop_quote_document_path(last_quote))
    follow_redirect!
    expect_inertia.to render_component("public/workshops/quote")
  end

  it "écrit un PDF au tutoiement, dont les lignes font le total du formulaire" do
    post public_workshop_quote_path, params: { choices: choices }, as: :json
    total = response.parsed_body["totalCents"]
    save_quote
    lines = last_quote.document["lines"]
    expect(lines.sum { |line| line["amount_cents"] }).to eq(total)
    expect(lines).to all(satisfy { |line| line["quantity"] * line["unit_cents"] == line["amount_cents"] })

    # Sans structure, le devis est au nom de la personne.
    text = pdf_text
    expect(text).to include("ST-2026-001", "Camille Dubois", "La totale", "Du vendredi 16 avril 2027 au dimanche 18 avril 2027", "Bon pour accord")
    expect(text).not_to match(/\b(vous|votre|vos)\b/i)
  end

  it "écrit une durée et des dates à convenir" do
    save_quote(formula: "libre", nights: 3, mode: "flexible", arrival: nil, months: %w[2027-05])
    expect(pdf_text).to include("Dates à convenir, en mai 2027", "3 nuits")
  end

  it "l'envoie au client, PDF joint, au tutoiement" do
    perform_enqueued_jobs { save_quote }
    mail = ActionMailer::Base.deliveries.find { |delivery| delivery.to == ["camille@example.com"] }
    expect(mail.subject).to include("ST-2026-001")
    expect(mail.attachments.map(&:filename)).to eq(["devis-ST-2026-001-les-4-sources.pdf"])
    expect(mail.text_part.decoded).to include("/reservation/stage/devis/#{last_quote.token}")
    expect(mail.subject + mail.text_part.decoded).not_to match(/\b(vous|votre|vos)\b/i)
  end

  it "rouvre le formulaire rempli, puis rattache la demande au devis" do
    save_quote
    quote = last_quote
    get public_workshop_path(devis: quote.token)
    expect(inertia.props[:saved].to_h.deep_stringify_keys["choices"]).to include("name" => "Voix libre", "hall" => "deux_salles")

    post public_workshop_path, params: { choices: choices.merge(quote: quote.token) }, as: :json
    expect(quote.reload.stay).to eq(Stay.last)
    expect(Stay.last.internal_notes.to_plain_text).to include("Fait suite au devis ST-2026-001")
  end

  it "ne s'ouvre pas par le formulaire des mises au vert" do
    save_quote
    get public_retreat_quote_document_path(last_quote)
    expect(response).to have_http_status(:not_found)
    get public_retreat_path(devis: last_quote.token)
    expect(inertia.props[:saved]).to be_nil
  end
end
