require "rails_helper"
require Rails.root.join("lib/xlsx/writer")

RSpec.describe Xlsx::Writer do
  def parts(file)
    Zip::File.open_buffer(StringIO.new(file)).to_h { |entry| [entry.name, entry.get_input_stream.read.force_encoding("UTF-8")] }
  end

  let(:file) do
    described_class.workbook([
      { sheet: "Balance", header: %w[Compte Solde], rows: [["550000", -12.5], described_class::Bold.new(["Total", 0.0])] },
      { sheet: "Grand livre", header: %w[Compte Date], rows: [["612000", Date.new(2026, 1, 1)]], filter: true, frozen: 1 }
    ])
  end

  it "écrit une feuille par tableau, toutes déclarées et bien formées" do
    contenu = parts(file)

    expect(contenu.keys).to include("xl/worksheets/sheet1.xml", "xl/worksheets/sheet2.xml")
    contenu.each_value { |xml| expect { Nokogiri::XML(xml, &:strict) }.not_to raise_error }
    expect(contenu["xl/workbook.xml"]).to include('name="Balance" sheetId="1"', 'name="Grand livre" sheetId="2"')
    expect(contenu["[Content_Types].xml"]).to include("sheet1.xml", "sheet2.xml")
  end

  it "garde un compte en texte, un montant en nombre, une date en date" do
    contenu = parts(file)

    expect(contenu["xl/worksheets/sheet1.xml"]).to include('t="inlineStr" s="2"><is><t xml:space="preserve">550000', '<c r="B2" s="3"><v>-12.5</v></c>', '<c r="B3" s="6"><v>0.0</v></c>')
    expect(contenu["xl/worksheets/sheet2.xml"]).to include('<c r="B2" s="4"><v>46023</v></c>', '<autoFilter ref="A1:B2"/>')
  end
end
