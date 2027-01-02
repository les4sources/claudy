require "rails_helper"

RSpec.describe FormInput do
  describe ".cents" do
    {
      "92,17" => 9_217, "92.17" => 9_217, "92" => 9_200, "12," => 1_200, " 92,1 " => 9_210, ",5" => 50, "-12,50" => -1_250,
      "1 234,56" => 123_456, "1\u00A0234,56 €" => 123_456, "1\u202F234,56" => 123_456,
      "1.234,56" => 123_456, "1,234.56" => 123_456, "1.234.567" => 123_456_700, "12.345.678,90 EUR" => 1_234_567_890,
      12.5 => 1_250, 40 => 4_000, "0" => 0
    }.each do |typed, cents|
      it("lit #{typed.inspect}") { expect(described_class.cents(typed)).to eq(cents) }
    end

    # 1,005 × 100 vaut 100,49999… en flottant.
    it("arrondit au centime sans erreur de flottant") { expect(described_class.cents("1,005")).to eq(101) }

    [nil, "", "  ", "abc", "12abc", "1-2", "€", "1e3", "--5"].each do |typed|
      it("rend nil pour #{typed.inspect}") { expect(described_class.cents(typed)).to be_nil }
    end
  end

  describe ".date" do
    it "lit une date, et rend nil pour le reste" do
      jour = Date.new(2026, 12, 31)

      expect(described_class.date("2026-12-31")).to eq(jour)
      expect(described_class.date("31/12/2026")).to eq(jour)
      expect(described_class.date(jour)).to eq(jour)
      expect(described_class.date(jour.in_time_zone)).to eq(jour)
      ["", nil, "2026-02-31", "n'importe quoi", "1" * 200].each { |typed| expect(described_class.date(typed)).to be_nil }
    end
  end

  describe ".month" do
    it "rend le premier du mois, ou nil" do
      expect(described_class.month("2026-12")).to eq(Date.new(2026, 12, 1))
      expect(described_class.month(Date.new(2026, 12, 9))).to eq(Date.new(2026, 12, 1))
      ["", nil, "2026-13", "décembre"].each { |typed| expect(described_class.month(typed)).to be_nil }
    end
  end
end
