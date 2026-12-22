require "rails_helper"

# Un gîte ET la tiny house dans un même séjour (Michael, 2026-12-22), à la
# création comme à l'édition ; et les personnes d'un séjour sans nuitée.
RSpec.describe "Séjour avec un gîte et la tiny house" do
  def lodging(name)
    Lodging.create!(name: name, price_night_cents: 40_000).tap do |l|
      l.rooms << Room.create!(name: "Chambre #{name}", level: 1)
    end
  end

  let!(:hulotte) { lodging("La Hulotte") }
  let!(:cheveche) { lodging("La Chevêche") }
  let!(:tiny) { lodging("Tiny house") }
  let(:arrival) { Date.new(2027, 3, 9) } # un mardi
  let(:tiny_night) { Pricing::Catalog.lodging_from_night_cents("Tiny house") }

  def draft(**attrs)
    Reservations::Draft.new({
      lodging_id: hulotte.id, arrival_date: arrival.iso8601, departure_date: (arrival + 2).iso8601,
      adults: 12, children: 0, dogs_count: 0, first_name: "Camille", last_name: "Martin",
      email: "camille@example.com", phone: "+32470112233"
    }.merge(attrs))
  end

  def create_stay(**attrs)
    builder = Reservations::Builder.new(draft: draft(**attrs), admin: true, status: "confirmed", source: "manual")
    expect(builder.run).to be(true), builder.error_message
    builder.stay
  end

  def update(stay, **attrs)
    updater = Stays::AdminUpdater.new(stay: stay.reload, draft: draft(**attrs), status: stay.status)
    expect(updater.run).to be(true), updater.error_message
    stay.reload
  end

  def lodgings(stay) = stay.bookables.grep(Booking).to_h { |b| [b.lodging.name, b.price_cents] }

  it "crée deux occupations dont les prix somment au total" do
    alone = create_stay.total_amount_cents
    Stay.last.stay_items.map(&:bookable).each { |b| b.reservations.destroy_all }
    stay = create_stay(extra_lodging_id: tiny.id, email: "autre@example.com")

    expect(lodgings(stay)).to eq("La Hulotte" => alone, "Tiny house" => 2 * tiny_night)
    expect(stay.total_amount_cents).to eq(alone + 2 * tiny_night)
    expect(Reservation.where(room: tiny.rooms).pluck(:date)).to contain_exactly(arrival, arrival + 1)
    expect(stay.decorate.occupants).to eq(adults: 12, children: 0)
  end

  it "la garde quand on rouvre et enregistre le formulaire" do
    stay = create_stay(extra_lodging_id: tiny.id)
    total = stay.total_amount_cents
    reopened = Stays::DraftReconstructor.call(stay)

    expect(reopened.extra_lodging).to eq(tiny)
    expect(reopened.lodging).to eq(hulotte)
    expect(reopened.lodging_night_ids.map(&:to_i).uniq).to eq([hulotte.id])

    updater = Stays::AdminUpdater.new(stay: stay, draft: reopened, status: "confirmed")
    expect(updater.run).to be(true), updater.error_message
    expect(lodgings(stay.reload).keys).to contain_exactly("La Hulotte", "Tiny house")
    expect(stay.total_amount_cents).to eq(total)
  end

  it "l'ajoute, la déplace et la retire à l'édition" do
    stay = create_stay
    update(stay, extra_lodging_id: tiny.id)
    expect(lodgings(stay).keys).to contain_exactly("La Hulotte", "Tiny house")

    update(stay, extra_lodging_id: tiny.id, lodging_id: cheveche.id,
                 arrival_date: (arrival + 7).iso8601, departure_date: (arrival + 8).iso8601)
    expect(lodgings(stay).keys).to contain_exactly("La Chevêche", "Tiny house")
    expect(Reservation.where(room: tiny.rooms).pluck(:date)).to eq([arrival + 7])

    update(stay, lodging_id: cheveche.id)
    expect(lodgings(stay).keys).to eq(["La Chevêche"])
    expect(Reservation.where(room: tiny.rooms)).to be_empty
  end

  it "retire les deux quand le séjour n'a plus d'hébergement" do
    stay = create_stay(extra_lodging_id: tiny.id)
    update(stay, lodging_id: nil)

    expect(stay.bookables.grep(Booking)).to be_empty
    expect(Reservation.count).to eq(0)
  end

  it "refuse une tiny house déjà prise, sauf en forçant" do
    create_stay(lodging_id: tiny.id, email: "autre@example.com")
    builder = Reservations::Builder.new(draft: draft(extra_lodging_id: tiny.id), admin: true)

    expect(builder.run).to be(false)
    expect(builder.error_message).to include("Tiny house")

    stay = create_stay(lodging_id: hulotte.id, arrival_date: (arrival + 20).iso8601, departure_date: (arrival + 21).iso8601)
    updater = Stays::AdminUpdater.new(stay: stay, draft: draft(extra_lodging_id: tiny.id), status: "confirmed")
    expect(updater.run).to be(false)
    expect(updater.error_message).to include("Tiny house")
  end

  it "traite la tiny house seule comme l'hébergement du séjour" do
    stay = create_stay(lodging_id: nil, extra_lodging_id: tiny.id)

    expect(lodgings(stay)).to eq("Tiny house" => 2 * tiny_night)
    expect(stay.decorate.occupants[:adults]).to eq(12)
  end

  it "garde le nombre de personnes d'un séjour sans nuitée" do
    Space.create!(name: "Petite Salle", code: "SAU")
    halls = [{ kind: "petite_salle", date: arrival.iso8601, period: "journee" }]
    stay = create_stay(lodging_id: nil, departure_date: arrival.iso8601, halls: halls)

    expect(stay.decorate.occupants).to eq(adults: 12, children: 0)
    expect(stay.bookables.sole.persons).to eq("12")
    expect(Stays::DraftReconstructor.call(stay).adults).to eq(12)

    update(stay, lodging_id: nil, departure_date: arrival.iso8601, halls: halls, adults: 9)
    expect(stay.decorate.occupants[:adults]).to eq(9)
    expect(stay.bookables.sole.persons).to eq("9")
  end

  it "compte les draps compris sans les facturer, édition comprise" do
    without = create_stay(email: "autre@example.com", arrival_date: (arrival + 7).iso8601, departure_date: (arrival + 9).iso8601)
    stay = create_stay(linen_single: 10, linen_double: 1, linen_included: true)

    expect(stay.linen_orders.sum(:quantity)).to eq(11)
    expect(stay.linen_orders.sum(:price_cents)).to eq(0)
    expect(stay.total_amount_cents).to eq(without.total_amount_cents)
    expect(Stays::DraftReconstructor.call(stay).linen_included).to be(true)

    update(stay, linen_single: 10, linen_double: 1)
    expect(stay.linen_orders.sum(:price_cents)).to eq(12_000)
  end
end
