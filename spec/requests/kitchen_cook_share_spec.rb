require "rails_helper"
require Rails.root.join("spec/support/finance_builders")

# Ce qu'on doit à la personne qui cuisine (Michael, 2026-12-29) : relevé et payé
# avec les relevés des porteurs. Un service n'est payé qu'UNE fois.
RSpec.describe "Cuisine — la part de qui cuisine", type: :request do
  include_context "en décembre 2026"

  include Devise::Test::IntegrationHelpers
  include FinanceBuilders

  let(:user) { User.create!(email: "compta-cuisine@les4sources.be", password: "password123") }
  let!(:entity) { LegalEntity.find_by(name: "Fondation Les 4 Sources") || build_legal_entity(name: "Fondation Les 4 Sources") }
  let!(:fiscal_year) { build_fiscal_year(entity) }
  let!(:fee_account) { build_general_account(code: "616000", name: "Rémunérations d'intervenants", klass: 6, nature: "expense") }
  let!(:supplier_account) { build_general_account(code: "440000", name: "Fournisseurs", klass: 4, nature: "liability") }
  let!(:accueil) { Team.create!(name: "Accueil") }
  let!(:company) { ThirdParty.create!(code: "SOC", name: "Société du Domaine", kind: "supplier") }
  let!(:cook) { Human.create!(name: "Camille", email: "camille@example.com", carrier_payee: company) }
  let!(:helper_human) { Human.create!(name: "Dominique", email: "dominique@example.com") }
  let(:customer) { Customer.create!(email: "groupe@example.com", first_name: "Léa", customer_type: "individual") }
  let(:stay) { Stay.create!(customer: customer, status: "confirmed", arrival_date: Date.current - 5, departure_date: Date.current - 3) }

  before do
    Setting.set("kitchen.repas.default_human_id", cook.id)
    sign_in user
  end

  def meal(**attrs)
    MealOrder.create!({ kind: "repas", moment: "midi", people: 10, date: Date.current - 4, contact_label: "Un groupe", responsible_human: cook,
                        status: "confirmed", validation: "accepted", skip_notifications: true }.merge(attrs))
  end

  def draft(human = cook)
    CarrierStatements::Generate.new(human: human, period_from: Date.current - 30, period_to: Date.current).run!
  end

  def props
    expect(response).to have_http_status(:ok)
    inertia.props.deep_stringify_keys
  end

  describe "la règle" do
    it "retire les consommables, puis prend 70 %" do
      { { kind: "repas" } => 7_000, { kind: "petit_dejeuner", moment: nil } => 4_900, { kind: "apero" } => 2_450,
        { kind: "gouter", moment: "gouter" } => 3_850 }.each do |attrs, cents|
        expect(meal(**attrs).cook_fee_effective_cents).to eq(cents), attrs.inspect
      end
    end

    it "suit les réglages, et un montant posé la remplace" do
      Setting.set("kitchen.cook.percent", 50)
      expect(meal.cook_fee_effective_cents).to eq(5_000)
      expect(meal(cook_fee_cents: 1_234).cook_fee_effective_cents).to eq(1_234)
    end

    it "ne doit rien pour un buffet, ni pour l'apéro d'un membre du collectif" do
      expect(meal(kind: "buffet_vege").cook_fee_effective_cents).to eq(0)
      expect(meal(kind: "apero", responsible_human: helper_human).cook_fee_effective_cents).to eq(0)
    end

    it "sert un petit déjeuner le matin, à 10 €" do
      expect(meal(kind: "petit_dejeuner", moment: "soir")).to have_attributes(moment: "matin", price_cents: 10_000)
    end
  end

  it "ne retient que ce qui est servi, ferme, à payer et pas déjà réglé" do
    served = meal
    meal(date: Date.current + 1)
    meal(status: "inquiry")
    meal(validation: "refused", refusal_reason: "Absente")
    meal(cook_fee_cents: 0)
    meal(cook_settled_on: Date.current - 1)
    expect(CarrierStatements::Selection.new(human: cook).meals).to eq([served])
  end

  it "relève, ajoute la TVA de la société, comptabilise au pôle Accueil, et ne paie pas deux fois" do
    meal
    meal(moment: "soir", people: 3, cook_fee_cents: 2_111)
    statement = draft
    expect(statement).to have_attributes(third_party: company, net_cents: 9_111, vat_cents: 1_913, total_fee_cents: 11_024, title: "Relevé de repas")
    expect(CarrierStatements::Selection.new(human: cook)).not_to be_any

    CarrierStatements::Issue.new(statement: statement).run!
    lines = JournalEntry.find_by!(source: statement).journal_lines
    expect(lines.find_by(general_account: fee_account)).to have_attributes(debit_cents: 11_024, team: accueil)
    expect(lines.find_by(general_account: supplier_account)).to have_attributes(credit_cents: 11_024, third_party: company)

    order = statement.meal_orders.first
    expect(order.update(cook_fee_cents: 1)).to be(false)
    expect(order.reload.update(notes: "Merci")).to be(true)
    get public_carrier_statement_path(statement.token)
    expect(response.body).to include("Relevé de repas", "TVA 21 % sur les repas", "Repas du midi · Un groupe · 10 pers.")
  end

  it "n'ajoute pas de TVA quand la personne est payée elle-même, et la pose quand le relevé est repassé à la société" do
    cook.update!(carrier_payee: nil)
    meal
    statement = draft
    expect(statement).to have_attributes(vat_cents: 0, total_fee_cents: 7_000)
    CarrierStatements::Issue.new(statement: statement).run!
    cook.update!(carrier_payee: company)
    CarrierStatements::Repost.new(statement: statement.reload).run!
    expect(statement.reload).to have_attributes(vat_cents: 1_470, total_fee_cents: 8_470)
    expect(JournalEntry.find_by!(source: statement).journal_lines.sum(:credit_cents)).to eq(8_470)
  end

  it "mêle activités et repas : la TVA ne porte que sur les repas" do
    experience = Experience.create!(name: "Pain au levain", human: cook, team: accueil, duration_hours: 2)
    slot = ExperienceAvailability.create!(experience: experience, available_on: Date.current - 4, starts_at: "10:00", duration_minutes: 120)
    booking = ExperienceBooking.create!(experience_availability: slot, stay: stay, participants: 2, status: "confirmed")
    booking.update_columns(outcome: "held", carrier_fee_cents: 8_000)
    meal
    statement = draft
    expect(statement).to have_attributes(title: "Relevé d'activités et de repas", vat_cents: 1_470, total_fee_cents: 16_470)
    CarrierStatements::Issue.new(statement: statement).run!
    expect(JournalEntry.find_by!(source: statement).journal_lines.sum(:debit_cents)).to eq(16_470)
    # Un relevé sans repas ne doit pas masquer les autres services (NOT IN et NULL).
    other = meal(date: Date.current - 2)
    expect(CarrierStatements::Selection.new(human: cook).meals).to eq([other])
    expect(CarrierStatements::Selection.new(human: cook).bookings).to be_empty
    expect(Reports::CarrierYear.new(year: other.date.year).totals.cents("pending")).to eq(7_000)
  end

  it "corrige, reporte et écarte une ligne du brouillon depuis l'écran" do
    kept, postponed, dropped = meal, meal(moment: "soir"), meal(date: Date.current - 3)
    statement = draft
    line = ->(order) { statement.carrier_statement_lines.find_by(meal_order: order) }

    patch finance_carrier_statement_line_path(statement, line.(kept)), params: { fee: "50,50" }
    expect(kept.reload.cook_fee_cents).to eq(5_050)
    delete finance_carrier_statement_line_path(statement, line.(postponed)), params: { pay: "1" }
    delete finance_carrier_statement_line_path(statement, line.(dropped)), params: { pay: "0" }
    expect(statement.reload).to have_attributes(net_cents: 5_050, vat_cents: 1_061)
    expect(CarrierStatements::Selection.new(human: cook).meals).to eq([postponed])

    get finance_carrier_statement_path(statement)
    expect(props["statement"]).to include("netCents" => 5_050, "vat" => { "label" => "TVA 21 % sur les repas", "cents" => 1_061 })
    expect(props["lines"].first["sourceUrl"]).to eq(edit_kitchen_order_path(kept))
    get finance_carrier_statements_path
    expect(props["carriers"].first["pending"].first).to include("id" => "repas-#{postponed.id}", "feeCents" => 7_000)
  end

  it "montre la part sur la fiche du service, et règle la règle dans Paramètres › Cuisine" do
    order = meal
    get edit_kitchen_order_path(order)
    expect(props["cook"]).to include("person" => "Camille", "feeCents" => 7_000, "state" => "À mettre sur un relevé")

    rule = { percent: "60", vat_percent: "21", consumables: { repas: "4,50", gouter: "1", petit_dejeuner: "3", apero: "1.5" } }
    patch kitchen_settings_path, params: { kitchen: { cook: rule } }
    expect(order.reload.cook_fee_effective_cents).to eq(6_300)
    patch kitchen_settings_path, params: { kitchen: { cook: rule.merge(percent: "beaucoup") } }
    expect(Kitchen::CookShare.percent).to eq(60)
  end

  describe Kitchen::RecordPastMeals do
    def record(**attributes)
      described_class.new(entries: [described_class::Entry.new(order: attributes.delete(:order), attributes: attributes)]).run!
    end

    it "inscrit un repas sans email et sans toucher au total du séjour" do
      stay.update!(arrival_date: Date.current - 4, departure_date: Date.current - 4)
      stay.service_lines.create!(label: "Disques", amount_cents: 500)
      stay.recompute_aggregates!
      ActionMailer::Base.deliveries.clear
      record(stay_id: stay.id, kind: "repas", date: Date.current - 4, people: 12, unit_price_cents: 1_500, cook_fee_cents: 8_400)
      expect(stay.reload).to have_attributes(total_amount_cents: 500, price_override_cents: 0)
      expect(stay.meal_orders.first).to have_attributes(price_cents: 18_000, validation: "accepted", responsible_human: cook)
      stay.recompute_aggregates!
      expect(stay.total_amount_cents).to eq(500)
      expect(ActionMailer::Base.deliveries).to be_empty
    end

    it "corrige un service passé, et refuse un service à venir" do
      order = meal
      record(order: order, unit_price_cents: 1_750, cook_fee_cents: 4_200)
      expect(order.reload).to have_attributes(price_cents: 17_500, cook_fee_cents: 4_200)
      expect { record(kind: "repas", contact_label: "X", date: Date.current + 3, people: 2, unit_price_cents: 1_500) }
        .to raise_error(described_class::Refused).and(change(MealOrder, :count).by(0))
    end
  end
end
