require "rails_helper"

RSpec.describe Events::DuplicateService do
  let!(:category) { EventCategory.create!(name: "Parties") }
  let(:source) do
    Event.create!(
      name: "Pizza party", event_category: category,
      starts_at: Time.zone.parse("2026-09-18 18:30"), ends_at: Time.zone.parse("2026-09-18 22:00"),
      location: "La grange", url: "https://example.org/inscription", attendees: 40, sales_amount_cents: 10_000,
      notes: "<div>Note interne</div>",
      web_page_url: "/evenements/pizza-party"
    )
  end

  it "prépare une copie non enregistrée, sans dates ni page web" do
    copy = described_class.new(event: source).call

    expect(copy).to be_new_record
    expect(copy.name).to eq("Pizza party")
    expect(copy.location).to eq("La grange")
    expect(copy.url).to eq("https://example.org/inscription")
    expect(copy.event_category).to eq(category)
    expect(copy.duplicate_of_id).to eq(source.id)

    expect(copy.starts_at).to be_nil
    expect(copy.ends_at).to be_nil
    expect(copy.published_at).to be_nil
    expect(copy.web_page_url).to be_nil
    expect(copy.attendees).to be_nil
    expect(copy.sales_amount_cents).to be_nil
    expect(Event.count).to eq(1)
  end

  it "reprend les heures, les notes internes, le pôle et le partage" do
    team = Team.create!(name: "Accueil")
    anna = Human.create!(name: "Anna")
    parti = Human.create!(name: "Parti")
    source.update!(team: team, organizer_share_percent: 60)
    source.event_organizers.create!(human: anna, weight: 2)
    source.event_organizers.create!(human: parti, weight: 1)
    parti.update!(status: "inactive")

    copy = described_class.new(event: source.reload).call

    expect([copy.starts_at_time, copy.ends_at_time]).to eq(["18:30", "22:00"])
    expect(copy.notes.to_plain_text).to eq("Note interne")
    expect(copy.team).to eq(team)
    expect(copy.organizer_share_percent).to eq(60)
    expect(copy.event_organizers.map { |organizer| [organizer.human, organizer.weight] }).to eq([[anna, 2]])
    expect(EventOrganizer.count).to eq(2)
  end

  it "laisse les heures vides pour un événement d'une journée entière" do
    source.update!(starts_at: Time.zone.parse("2026-09-18"), ends_at: Time.zone.parse("2026-09-19"))

    copy = described_class.new(event: source).call

    expect([copy.starts_at_time, copy.ends_at_time]).to eq([nil, nil])
  end
end
