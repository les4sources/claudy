require "rails_helper"

# Un `data-controller` sans contrôleur enregistré ne fait rien et ne dit rien :
# le bouton « Copier » de la page du séjour est resté muet comme ça.
RSpec.describe "Contrôleurs Stimulus des pages publiques" do
  setup = Rails.root.join("app/frontend/utils/setupStimulus.public.js").read
  registered = setup.scan(/^application\.register\('([\w-]+)'/).flatten +
               Rails.root.glob("app/frontend/controllers/public/*_controller.js").map { |f| "public--#{f.basename('_controller.js').to_s.tr('_', '-')}" } +
               ["turbo-modal--component"]

  Rails.root.glob("app/views/{public,portal,layouts}/**/*.{slim,erb}").each do |view|
    used = view.read.scan(/data-controller="([^"]+)"/).flatten.flat_map(&:split).uniq
    next if used.empty?

    it "enregistre ceux de #{view.relative_path_from(Rails.root.join('app/views'))}" do
      expect(used - registered).to be_empty
    end
  end
end
