require "rails_helper"

# La fiche activité affiche un calendrier MENSUEL des disponibilités. Poser ou
# retirer un créneau ramène au mois affiché, où la case a changé.
RSpec.describe "Disponibilités d'activité (calendrier mensuel)", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { User.create!(email: "porteur@les4sources.be", password: "password123") }
  let(:experience) { Experience.create!(name: "Balade en forêt", duration_hours: 2) }
  let(:month_start) { Date.today.beginning_of_month }
  # Les créneaux à poser vivent le mois PROCHAIN, dont chaque jour est futur :
  # « le 15 du mois courant ou demain » tombait hors de la grille affichée le
  # dernier jour du mois (échec constaté le 2026-09-30).
  let(:future_month) { Date.today.next_month.beginning_of_month }
  let(:future_month_param) { future_month.strftime("%Y-%m") }

  before { sign_in user }

  def calendar = inertia.props[:calendar]
  def dates = calendar["days"].pluck("date")
  def cells = calendar["rows"].flat_map { |row| row["cells"] }
  def cell(date, time) = calendar["rows"].find { |row| row["time"] == time }["cells"][dates.index(date.iso8601)]

  describe "GET /experiences/:id" do
    it "ouvre sur le mois en cours, une colonne par jour et une ligne par heure de début" do
      get experience_path(experience)

      expect_inertia.to render_component("experiences/show")
      expect(dates).to eq((month_start..month_start.end_of_month).map(&:iso8601))
      expect(calendar["rows"].first).to include("time" => "08:00", "label" => "8h")
      expect(calendar["rows"].pluck("cells").map(&:size).uniq).to eq([month_start.end_of_month.day])
      expect(calendar["blockHours"]).to eq("2 h")
    end

    it "navigue vers un autre mois via ?month=YYYY-MM" do
      other = (month_start >> 2) # deux mois plus tard
      get experience_path(experience, month: other.strftime("%Y-%m"))

      expect(response).to have_http_status(:ok)
      expect(dates).to eq((other..other.end_of_month).map(&:iso8601))
    end

    it "invite à renseigner la durée quand l'activité n'en a pas" do
      no_duration = Experience.create!(name: "Atelier sans durée")
      get experience_path(no_duration)

      expect(calendar["blockHours"]).to be_nil
      expect(calendar["rows"]).to be_empty
    end

    it "marque le créneau posé comme occupé" do
      # Un jour futur du mois courant pour éviter la case "past".
      future_day = future_month + 15
      experience.experience_availabilities.create!(available_on: future_day, starts_at: "10:00")

      get experience_path(experience, month: future_month_param)

      expect(cell(future_day, "10:00")).to include("state" => "taken", "booked" => 0)
      expect(cell(future_day, "14:00")).to eq("state" => "free")
    end
  end

  describe "POST — poser un bloc" do
    let(:target_day) { future_month + 20 }

    it "pose le créneau et revient au mois affiché, sans message" do
      expect {
        post experience_experience_availabilities_path(experience, month: future_month_param),
             params: { experience_availability: { available_on: target_day.iso8601, starts_at: "14:00" } }
      }.to change(ExperienceAvailability, :count).by(1)

      expect(ExperienceAvailability.last.duration_minutes).to eq(120)
      expect(response).to redirect_to(experience_path(experience, month: future_month_param))
      expect(flash).to be_empty
      follow_redirect!
      expect(cell(target_day, "14:00")).to include("state" => "taken")
    end

    it "refuse un chevauchement et le signale" do
      experience.experience_availabilities.create!(available_on: target_day, starts_at: "10:00")

      expect {
        post experience_experience_availabilities_path(experience, month: future_month_param),
             params: { experience_availability: { available_on: target_day.iso8601, starts_at: "11:00" } }
      }.not_to change(ExperienceAvailability, :count)

      expect(flash[:alert]).to match(/chevauche/)
    end
  end

  # Rattraper une activité tenue sans créneau posé : l'équipe peut poser un
  # bloc dans le passé ; un porteur restreint, non.
  describe "jours passés" do
    let(:past_month) { Date.today.prev_month.beginning_of_month }
    let(:past_month_param) { past_month.strftime("%Y-%m") }
    let(:past_day) { past_month + 10 }

    it "propose des cases libres sur les jours passés à l'équipe" do
      get experience_path(experience, month: past_month_param)

      expect(cell(past_day, "08:00")).to eq("state" => "free")
      expect(cells.pluck("state")).not_to include("past")
    end

    it "laisse l'équipe poser un créneau à une date passée" do
      expect {
        post experience_experience_availabilities_path(experience, month: past_month_param),
             params: { experience_availability: { available_on: past_day.iso8601, starts_at: "10:00" } }
      }.to change(ExperienceAvailability, :count).by(1)
    end

    context "porteur restreint" do
      let(:carrier) { Human.create!(name: "Porteur") }
      let(:user) do
        User.create!(email: "porteur@les4sources.be", password: "password123",
                     human: carrier, restricted_to_experiences: true)
      end
      let(:experience) { Experience.create!(name: "Balade en forêt", duration_hours: 2, human: carrier) }

      it "verrouille les jours passés de sa grille" do
        get experience_path(experience, month: past_month_param)

        expect(cells.pluck("state").uniq).to eq(["past"])
      end

      it "refuse un créneau à une date passée" do
        expect {
          post experience_experience_availabilities_path(experience, month: past_month_param),
               params: { experience_availability: { available_on: past_day.iso8601, starts_at: "10:00" } }
        }.not_to change(ExperienceAvailability, :count)

        expect(flash[:alert]).to match(/date passée/)
      end
    end
  end

  describe "DELETE — retirer un bloc" do
    let(:target_day) { future_month + 22 }

    it "retire le créneau et revient au mois affiché" do
      availability = experience.experience_availabilities.create!(available_on: target_day, starts_at: "16:00")

      expect {
        delete experience_experience_availability_path(experience, availability, month: future_month_param)
      }.to change(ExperienceAvailability, :count).by(-1)

      expect(response).to redirect_to(experience_path(experience, month: future_month_param))
    end
  end
end
