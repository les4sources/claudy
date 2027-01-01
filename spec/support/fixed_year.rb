# frozen_string_literal: true

# Ces specs ouvrent l'exercice 2026 et datent leurs pièces de 2026, mais le code
# testé comptabilise « aujourd'hui » : le 1er janvier 2027, 112 exemples sont
# tombés d'un coup faute d'exercice ouvert. On les joue donc en décembre 2026.
# À inclure en PREMIÈRE ligne, avant tout `let!`.
RSpec.shared_context "en décembre 2026" do
  include ActiveSupport::Testing::TimeHelpers

  before { travel_to Time.zone.local(2026, 12, 15, 10) }
  after { travel_back }
end
