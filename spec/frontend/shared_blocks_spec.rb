require "rails_helper"

# « Un besoin qui revient sur deux écrans devient un composant, jamais une
# copie » (docs/ecrans-react.md). Le 2026-12-21, trois écrans avaient leurs
# propres fenêtres, boutons et confirmations du navigateur : ils ne
# profitaient d'aucune correction faite au bloc commun. Ce recensement lit les
# pages et les composants d'écran ; seul `components/ui` écrit ces briques.
RSpec.describe "Blocs communs des écrans React" do
  INTERDITS = {
    "confirm() du navigateur : Confirm ou ActionButton confirm" => /\bwindow\.(confirm|alert|prompt)\(/,
    "fenêtre écrite à la main : Dialog ou FullScreen" => /<dialog[\s>]|role="dialog"/,
    "bouton écrit à la main : Button" => /<(button|a)\s[^<]*?className=(["'`]|\{`)ui-btn\b/m,
    "tableau du design system écrit à la main : Table" => /className="ui-table\b/
  }.freeze

  def sources
    Dir[Rails.root.join("app/frontend/{pages,components}/**/*.tsx")].sort.reject do |chemin|
      chemin.include?("/components/ui/") || chemin.end_with?(".test.tsx")
    end
  end

  INTERDITS.each do |regle, motif|
    it "n'a aucune copie — #{regle}" do
      copies = sources.flat_map do |chemin|
        code = File.read(chemin).gsub(%r{^\s*(//|\*|/\*).*$}, "")
        code.enum_for(:scan, motif).map do
          "#{chemin.delete_prefix("#{Rails.root}/")}:#{code[0, Regexp.last_match.begin(0)].count("\n") + 1}"
        end
      end

      expect(copies).to be_empty
    end
  end
end
