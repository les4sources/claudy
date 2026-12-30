require "rails_helper"

# Trois semaines sans nouvelles : la cloche des porteurs, jamais d'email.
RSpec.describe Projects::Nudge do
  let(:now) { Time.zone.local(2026, 12, 30, 8) }
  let(:human) { Human.create!(name: "Malau") }
  let!(:user) { User.create!(email: "malau@les4sources.be", password: "password123", human: human) }
  let(:team) { Team.create!(name: "Pôle Technique") }

  def project(name, status: "active", age: 4.weeks)
    Project.create!(name: name, team: team, carriers: [human], status: status).tap { |one| one.update_columns(created_at: now - age) }
  end

  it "rappelle les projets en cours restés sans nouvelles, une fois toutes les trois semaines" do
    vieux = project("Mare")
    project("Tout neuf", age: 2.days)
    project("Sauna", status: "paused")
    suivi = project("Four")
    suivi.points.create!(author: user, body: "Ça avance.", created_at: now - 3.days)

    expect { expect(described_class.new(now: now).run!).to eq([vieux]) }.not_to(change { ActionMailer::Base.deliveries.size })
    expect(Notification.where(recipient: user).sole).to have_attributes(title: "« Mare » : où on en est ?", url: "/projects/#{vieux.id}?point=1")

    expect(described_class.new(now: now + 1.day).run!).to be_empty
    expect(described_class.new(now: now + 22.days).run!).to include(vieux)
  end
end
