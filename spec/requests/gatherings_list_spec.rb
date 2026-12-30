require "rails_helper"

# La liste des rassemblements et leur formulaire, en React (2026-12-26).
RSpec.describe "Liste et formulaire des rassemblements", type: :request do
  include Devise::Test::IntegrationHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { User.create!(email: "liste@les4sources.be", password: "password123") }
  let(:conseil) { GatheringCategory.create!(name: "Conseil", color: "emerald", default_start_time: "09:00", default_duration_minutes: 180) }

  before do
    sign_in user
    travel_to Time.zone.local(2026, 12, 10, 10, 30)
  end

  def gathering(starts_at, ends_at, category: conseil, **attributes)
    Gathering.create!(gathering_category: category, starts_at: Time.zone.parse(starts_at), ends_at: Time.zone.parse(ends_at), **attributes)
  end

  def titles = inertia.props[:gatherings].map { |row| row["title"] }

  it "montre ce qui vient, le plus proche d'abord, et garde le passé à part" do
    gathering("2027-01-14 09:00", "2027-01-14 12:00", name: "En janvier")
    gathering("2026-12-10 09:00", "2026-12-10 12:00", name: "Maintenant", location: "Verger")
    gathering("2026-11-26 09:00", "2026-11-26 12:00", name: "En novembre")

    get gatherings_path

    expect_inertia.to render_component("gatherings/index")
    expect(titles).to eq(["Maintenant", "En janvier"])
    expect(inertia.props[:gatherings].first).to include(
      "moment" => "Ce jeudi de 9h à 12h", "status" => { "kind" => "pre", "label" => "En cours" }, "location" => "Verger",
      "category" => { "name" => "Conseil", "color" => "#047857" }
    )
    expect(inertia.props[:gatherings].last["moment"]).to eq("Jeudi 14 janvier 2027 de 9h à 12h")
    expect(inertia.props[:views].map { |view| view.values_at("label", "count", "current") }).to eq([["À venir", 2, true], ["Passés", 1, false]])

    get gatherings_path(vue: "passes")
    expect(titles).to eq(["En novembre"])
  end

  it "range ce qui vient par mois, et ce qui est en cours dans le mois actuel" do
    gathering("2026-11-28 09:00", "2026-12-12 17:00", name: "À cheval")
    gathering("2026-12-18 09:00", "2026-12-18 12:00", name: "En décembre")
    gathering("2027-01-14 09:00", "2027-01-14 12:00", name: "En janvier")

    get gatherings_path

    expect(inertia.props[:gatherings].map { |row| row.values_at("title", "month") }).to eq(
      [["À cheval", "Décembre 2026"], ["En décembre", "Décembre 2026"], ["En janvier", "Janvier 2027"]]
    )
  end

  it "laisse les absences et les congés à l'agenda" do
    vacances = GatheringCategory.create!(name: "Vacances", color: "red", kind: "absence")
    gathering("2026-12-20 09:00", "2026-12-24 12:00", category: vacances)

    get gatherings_path

    expect(titles).to be_empty
  end

  it "écrit une période de plusieurs jours sans répéter le mois" do
    gathering("2026-12-18 09:00", "2026-12-20 17:00")
    gathering("2026-12-30 09:00", "2027-01-02 17:00")

    get gatherings_path

    expect(inertia.props[:gatherings].map { |row| row["moment"] }).to eq(["Du 18 au 20 décembre", "Du 30 décembre au 2 janvier 2027"])
  end

  it "ouvre le formulaire sur le rassemblement, avec les horaires habituels de chaque type" do
    record = gathering("2026-12-18 09:30", "2026-12-18 17:00", notes: "<p>Des gants</p>")

    get edit_gathering_path(record)

    expect(inertia.props[:gathering]).to include("startsAtDate" => "2026-12-18", "startsAtTime" => "09:30", "endsAtTime" => "17:00",
                                                 "gatheringCategoryId" => conseil.id.to_s, "notesHtml" => a_string_including("Des gants"))
    expect(inertia.props[:categories].sole).to include("label" => "Conseil", "startsAt" => "09:00", "minutes" => 180)
  end

  it "rend chaque refus sous son champ" do
    post gatherings_path, params: { gathering: { gathering_category_id: "", starts_at_date: "2026-12-18", starts_at_time: "14:00",
                                                 ends_at_date: "2026-12-17", ends_at_time: "15:00" } }

    expect(response).to redirect_to(new_gathering_path)
    follow_redirect!
    expect(inertia.props[:errors].keys).to contain_exactly("endsAtDate", "gatheringCategoryId")
    expect(Gathering.count).to eq(0)
  end
end
