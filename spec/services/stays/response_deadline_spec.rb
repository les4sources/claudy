require "rails_helper"

# 72h ouvrées pour répondre à une mise au vert (Michael, 2026-12-22).
RSpec.describe Stays::ResponseDeadline do
  def due(at) = described_class.new(Time.zone.parse(at)).due_at

  it "compte trois jours ouvrés, week-end et fériés exclus" do
    expect(due("2027-03-08 14:05")).to eq(Time.zone.parse("2027-03-11 14:05"))
    # Jeudi → mardi, par-dessus le week-end.
    expect(due("2027-03-11 10:00")).to eq(Time.zone.parse("2027-03-16 10:00"))
    # Samedi : on part de lundi, 0h.
    expect(due("2027-03-13 18:00")).to eq(Time.zone.parse("2027-03-18 00:00"))
    # Noël 2026 tombe un vendredi, le Nouvel An aussi.
    expect(due("2026-12-23 09:00")).to eq(Time.zone.parse("2026-12-29 09:00"))
  end

  it "connaît les fêtes mobiles" do
    expect(BelgianHolidays.easter(2027)).to eq(Date.new(2027, 3, 28))
    expect([Date.new(2027, 3, 29), Date.new(2027, 5, 6), Date.new(2027, 5, 17)]).to all(satisfy { |d| BelgianHolidays.holiday?(d) })
    expect(BelgianHolidays.working_day?(Date.new(2027, 3, 30))).to be(true)
  end

  it "prévient au dernier jour ouvré, puis dit le dépassement" do
    deadline = described_class.new(Time.zone.parse("2027-03-08 14:00"))

    expect(deadline.near?(Time.zone.parse("2027-03-10 13:00"))).to be(false)
    expect(deadline.near?(Time.zone.parse("2027-03-10 14:00"))).to be(true)
    expect(deadline.label(Time.zone.parse("2027-03-10 14:00"))).to match(/\ARéponse promise avant le jeudi 11 mars à 14h\z/i)
    expect(deadline.label(Time.zone.parse("2027-03-12 09:00"))).to include("délai dépassé")
  end

  it "ne concerne que les mises au vert et les stages en ligne encore en attente" do
    retreat = { status: "pending", category: "retreat", source: "reservation", created_at: Time.current }

    expect(described_class.for(Stay.new(retreat))).to be_present
    expect(described_class.for(Stay.new(retreat.merge(category: "workshop_retreat")))).to be_present
    [{ status: "confirmed" }, { category: "family" }, { source: "manual" }].each do |other|
      expect(described_class.for(Stay.new(retreat.merge(other)))).to be_nil
    end
  end
end
