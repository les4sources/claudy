require "rails_helper"

RSpec.describe ReservedByContact do
  def booking(**attrs)
    Booking.create!({ firstname: "Anne", from_date: "2026-05-01", to_date: "2026-05-03", adults: 2, status: "pending",
                      price_cents: 45_050 }.merge(attrs))
  end

  it "retrouve une réservation par son prix exact, avec une virgule ou un point" do
    found = booking
    booking(price_cents: 45_000)

    expect(Booking.search("450,50")).to contain_exactly(found)
    expect(Booking.search("450.50")).to contain_exactly(found)
  end

  it "cherche le « % » tapé tel quel, sans tout ramener" do
    booking
    expect(Booking.search("%")).to be_empty
  end

  it "donne un nouveau jeton à une copie, même d'une réservation supprimée" do
    original = booking
    copy = original.dup
    original.soft_delete!
    copy.save!

    expect(copy.token).to be_present
    expect(copy.token).not_to eq(original.token)
  end
end
