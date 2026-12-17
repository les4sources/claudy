require "rails_helper"
require Rails.root.join("lib/ods/reader")

RSpec.describe Ods::Reader do
  # Un .ods minimal, comme LibreOffice l'écrit : cellules et lignes répétées,
  # espaces compressés, valeur affichée différente de la valeur stockée.
  def ods(table_xml)
    content = <<~XML
      <?xml version="1.0" encoding="UTF-8"?>
      <office:document-content xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0"
        xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0" xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0">
        <office:body><office:spreadsheet>#{table_xml}</office:spreadsheet></office:body>
      </office:document-content>
    XML
    Zip::OutputStream.write_buffer(StringIO.new) do |zip|
      zip.put_next_entry("mimetype")
      zip.write("application/vnd.oasis.opendocument.spreadsheet")
      zip.put_next_entry("content.xml")
      zip.write(content)
    end.string
  end

  it "lit le texte affiché de chaque cellule, en dépliant les répétitions" do
    file = ods(<<~XML)
      <table:table table:name="Feuille1">
        <table:table-row><table:table-cell><text:p>Intro</text:p></table:table-cell></table:table-row>
        <table:table-row table:number-rows-repeated="2"><table:table-cell table:number-columns-repeated="1024"/></table:table-row>
        <table:table-row>
          <table:table-cell><text:p>Pôle</text:p></table:table-cell>
          <table:table-cell table:number-columns-repeated="2"><text:p>Qui<text:s text:c="2"/>?</text:p></table:table-cell>
          <table:table-cell office:value-type="float" office:value="50"><text:p>50,00 €</text:p></table:table-cell>
          <table:table-cell office:value-type="float" office:value="3"/>
          <table:table-cell table:number-columns-repeated="16000"/>
        </table:table-row>
        <table:table-row><table:table-cell><text:p>ligne 1</text:p><text:p>ligne 2</text:p></table:table-cell></table:table-row>
        <table:table-row table:number-rows-repeated="1048570"><table:table-cell table:number-columns-repeated="1024"/></table:table-row>
      </table:table>
    XML

    sheet = described_class.call(file).first
    expect(sheet.name).to eq("Feuille1")
    expect(sheet.rows).to eq(1 => ["Intro"], 4 => ["Pôle", "Qui  ?", "Qui  ?", "50,00 €", "3"], 5 => ["ligne 1\nligne 2"])
  end

  it "refuse ce qui n'est pas un classeur" do
    expect { described_class.call("bonjour") }.to raise_error(Ods::ReadError)
  end
end
