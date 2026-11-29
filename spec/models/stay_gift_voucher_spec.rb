require "rails_helper"

# Ce qu'un bon cadeau peut payer sur un séjour (Michael, 2026-11-29, lot 2) :
# tout, sauf les repas, le bar et les Pizza Party ; jamais plus que le reste dû.
RSpec.describe Stay do
  let(:customer) { Customer.create!(first_name: "Léa", last_name: "Martin", email: "lea@example.test") }
  let(:stay) { Stay.create!(customer: customer, arrival_date: Date.current + 30, departure_date: Date.current + 32) }

  it "laisse les repas hors de ce qu'un bon peut payer" do
    repas = MealOrder.create!(stay: stay, kind: "repas", moment: "midi", date: Date.current + 30, people: 10,
                              status: "requested", skip_notifications: true)
    repas.update_columns(price_cents: 100_00)
    stay.update_columns(total_amount_cents: 300_00)

    expect(stay.gift_voucher_eligible_cents).to eq(200_00)
    expect(stay.gift_voucher_redeemable_cents).to eq(200_00)

    Payment.create!(stay: stay, amount_cents: 250_00, payment_method: "bank_transfer", status: "paid")
    expect(stay.gift_voucher_redeemable_cents).to eq(50_00)
  end
end
