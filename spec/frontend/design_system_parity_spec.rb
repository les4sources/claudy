require "rails_helper"

# Les écrans React reprennent les pictogrammes et formes de statut du design
# system v2 (app/frontend/components/ui/glyphs.ts). La source de vérité reste
# `InterfaceHelper` : une copie qui dériverait dessinerait un autre trait d'un
# écran à l'autre.
RSpec.describe "Design system v2 côté React" do
  def ts_table(name)
    source = Rails.root.join("app/frontend/components/ui/glyphs.ts").read
    body = source[/export const #{name} = \{\n(.*?)\n\} as const/m, 1]
    raise "#{name} introuvable dans glyphs.ts" unless body

    body.scan(/^  (\w+): '(.*)',$/).to_h { |key, value| [key.to_sym, value] }
  end

  it "copie les pictogrammes à l'identique" do
    icons = ts_table("ICONS")
    expect(icons).not_to be_empty
    icons.each { |key, path| expect(path).to eq(InterfaceHelper::ICONS.fetch(key)), "pictogramme #{key}" }
  end

  it "copie toutes les formes de statut à l'identique" do
    expect(ts_table("STATUS_SHAPES")).to eq(InterfaceHelper::STATUS_SHAPES)
  end
end
