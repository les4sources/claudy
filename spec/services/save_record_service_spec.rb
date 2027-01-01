require "rails_helper"

RSpec.describe SaveRecordService do
  def params(**attributes) = ActionController::Parameters.new(space: attributes)

  it "crée, puis modifie la même fiche avec les mêmes champs" do
    service = Spaces::SaveService.new
    expect(service.run(params(name: "Salle", code: "SAL", capacity: 2))).to be(true)

    expect(Spaces::SaveService.new(space: service.space).run(params(capacity: 3))).to be(true)
    expect(service.space.reload).to have_attributes(name: "Salle", capacity: 3)
  end

  it "ignore un champ hors du formulaire" do
    service = Spaces::SaveService.new
    service.run(params(name: "Salle", code: "SAL", deleted_at: Time.current))

    expect(service.space.deleted_at).to be_nil
  end

  it "n'enregistre rien quand la suite échoue" do
    allow_any_instance_of(Gatherings::SyncTeams).to receive(:run!).and_raise(ServiceError, "Pôle introuvable.")
    gathering = { name: "Réunion", starts_at_date: "2026-05-01", starts_at_time: "09:00", ends_at_date: "2026-05-01", ends_at_time: "10:00",
                  gathering_category_id: GatheringCategory.create!(name: "Réunion", color: "#336699").id }
    service = Gatherings::SaveService.new

    expect { expect(service.run(ActionController::Parameters.new(gathering: gathering))).to be(false) }.not_to change(Gathering, :count)
    expect(service.error_message).to eq("Pôle introuvable.")
  end
end
