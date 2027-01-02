require "rails_helper"

# Une adresse abîmée (lien coupé, robot) ouvre la page au jour même.
RSpec.describe "Date illisible dans l'adresse", type: :request do
  before { sign_in User.create!(email: "dates@les4sources.be", password: "password123") }

  ["pas-une-date", "2026-13-45", ""].each do |date|
    it "ouvre l'agenda et l'agenda des Sourciers avec « #{date} »" do
      get root_path(date: date, jour: date)
      expect(response).to have_http_status(:ok)

      get sourciers_agenda_path(date: date)
      expect(response).to have_http_status(:ok)
    end
  end
end
