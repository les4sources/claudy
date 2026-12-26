require "rails_helper"

# Calendrier global MENSUEL de /experiences (2026-07-20, remplace la vue
# semaine de l'epic #25) : une ligne par activité, un badge « nombre de
# créneaux » par jour — jamais le détail des créneaux.
RSpec.describe "Experiences — calendrier global de l'index", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "agent@les4sources.be", password: "password123") }
  let(:month) { Date.today.next_month.beginning_of_month }
  let(:balade) { Experience.create!(name: "Balade avec les ânes", duration_hours: 2) }
  let(:poterie) { Experience.create!(name: "Atelier poterie", duration_hours: 3) }

  before { sign_in user }

  def calendar = inertia.props[:calendar]

  it "rend le calendrier même sans aucun créneau" do
    balade

    get experiences_path

    expect(response).to have_http_status(:ok)
    expect(calendar["rows"]).to be_empty
    expect(calendar["days"].size).to eq(Date.current.end_of_month.day)
    expect(calendar["currentUrl"]).to be_nil
  end

  it "affiche une ligne par activité avec le NOMBRE de créneaux par jour, pas le détail" do
    2.times { |i| ExperienceAvailability.create!(experience: balade, available_on: month + 3, starts_at: "#{10 + i * 3}:00") }
    ExperienceAvailability.create!(experience: poterie, available_on: month + 5, starts_at: "14:00")

    get experiences_path, params: { month: month.strftime("%Y-%m") }

    expect(calendar["rows"].pluck("name", "url")).to contain_exactly(["Balade avec les ânes", experience_path(balade)],
                                                                     ["Atelier poterie", experience_path(poterie)])
    counts = calendar["rows"].to_h { |row| [row["name"], row["counts"]] }
    expect(counts["Balade avec les ânes"].each_with_index.reject { |count, _| count.nil? }).to eq([[2, 3]])
    expect(counts["Atelier poterie"].each_with_index.reject { |count, _| count.nil? }).to eq([[1, 5]])
  end

  it "navigue vers un autre mois via ?month=" do
    target = month.next_month
    ExperienceAvailability.create!(experience: balade, available_on: target + 4, starts_at: "10:00")

    get experiences_path, params: { month: target.strftime("%Y-%m") }

    expect(calendar["label"]).to eq(I18n.l(target, format: "%B %Y").capitalize)
    expect(calendar["rows"].sole["name"]).to eq("Balade avec les ânes")
  end

  it "ignore un ?month= illisible et retombe sur le mois courant" do
    get experiences_path, params: { month: "grumpf" }

    expect(response).to have_http_status(:ok)
    expect(calendar["label"]).to eq(I18n.l(Date.today, format: "%B %Y").capitalize)
  end

  it "n'affiche pas de ligne pour une activité sans créneau dans le mois affiché" do
    poterie
    ExperienceAvailability.create!(experience: balade, available_on: month + 3, starts_at: "10:00")

    get experiences_path, params: { month: month.strftime("%Y-%m") }

    expect(calendar["rows"].pluck("name")).to eq(["Balade avec les ânes"])
  end
end
