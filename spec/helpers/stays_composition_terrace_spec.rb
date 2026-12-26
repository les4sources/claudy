require "rails_helper"

# Composition de la fiche client : la terrasse est une occupation de JOUR,
# distincte de la tente (Michael, 2026-07-20).
RSpec.describe StaysCompositionHelper, "terrasse", type: :helper do
  it "dit « Terrasse », jamais « Tente »" do
    day = Date.today + 10
    customer = Customers::UpsertByEmail.call(email: "fiche@example.com", attrs: { first_name: "Fiche" })
    stay = Stay.create!(customer: customer, source: "manual", status: "confirmed",
                        arrival_date: day, departure_date: day + 1)
    terrace = CampingBooking.create!(firstname: "Fiche", from_date: day, to_date: day + 1,
                                     people: 4, status: "confirmed", kind: "terrasse",
                                     price_cents: 1_000)
    StayItem.create!(stay: stay, bookable: terrace)

    expect(helper.stay_composition_labels(stay.reload)).to eq(["Terrasse"])
  end
end
