require "rails_helper"

# Un porteur restreint et l'outil MCP `disponibilites` lisent encore les créneaux
# ouverts pendant une période. L'équipe retrouve ceux d'un séjour PASSÉ (Michael
# 2026-10-01).
RSpec.describe ExperienceAvailability, ".assignable_between" do
  let(:experience) { Experience.create!(name: "Bijoux en récup", duration_hours: 3) }
  let(:day) { Date.current - 10 }
  let!(:slot) { experience.experience_availabilities.create!(available_on: day, starts_at: "14:00") }
  let(:team) { User.create!(email: "equipe-fenetre@les4sources.be", password: "password123") }

  it "garde les créneaux passés dans la fenêtre du séjour pour l'équipe" do
    expect(described_class.assignable_between(team, day, day)).to include(slot)
  end

  it "reste sur l'à-venir sans fenêtre" do
    expect(described_class.assignable_between(team, nil, nil)).not_to include(slot)
  end

  it "reste sur l'à-venir pour un porteur restreint" do
    carrier = Human.create!(name: "Porteur")
    experience.update!(human: carrier)
    restricted = User.create!(email: "porteur-fenetre@les4sources.be", password: "password123",
                              human: carrier, restricted_to_experiences: true)

    expect(described_class.assignable_between(restricted, day, day)).not_to include(slot)
  end

  it "ne propose jamais le créneau posé pour un groupe" do
    slot.update!(for_group: true)
    expect(described_class.assignable_between(team, day, day)).to be_empty
  end
end
