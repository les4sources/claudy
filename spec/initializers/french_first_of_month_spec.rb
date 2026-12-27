require "rails_helper"

RSpec.describe FrenchFirstOfMonth do
  let(:first) { Date.new(2026, 12, 1) }

  it "écrit le premier du mois à l'ordinal, quel que soit le format" do
    expect(I18n.l(first, format: "%-d %B %Y")).to eq("1er décembre 2026")
    expect(I18n.l(first, format: "%A %-d %B")).to eq("mardi 1er décembre")
    expect(I18n.l(first, format: :long)).to include("1er décembre 2026")
    expect(I18n.l(first.in_time_zone, format: "%-d %B à %Hh%M")).to eq("1er décembre à 00h00")
  end

  it "laisse les autres jours et les dates chiffrées" do
    expect(I18n.l(Date.new(2026, 12, 21), format: "%-d %B")).to eq("21 décembre")
    expect(I18n.l(first, format: "%-d/%-m")).to eq("1/12")
    expect(I18n.l(first, format: "%d/%m/%Y")).to eq("01/12/2026")
  end
end
