require "rails_helper"

RSpec.describe Documents::Export do
  let(:markdown) do
    <<~MARKDOWN
      # Accueil & visite

      Une **journée** de *plantation*, ~~pluie~~ → [le site](https://www.les4sources.be) 💫  
      à la ligne

      - [ ] Café
      - [x] Salle
        - grande

      3. Trois

      > Citation

      | Heure | Prix |
      | --- | ---: |
      | 9 h | 12 € |
      | **Toute la largeur** | |

      ```
        code <b>
      ```

      ---
    MARKDOWN
  end

  def odt(text)
    entries = {}
    Zip::InputStream.open(StringIO.new(Documents::Export::Odt.new(text, title: "Accueil").render)) do |zip|
      while (entry = zip.get_next_entry)
        entries[entry.name] = zip.read.to_s.force_encoding("UTF-8")
      end
    end
    entries
  end

  it "lit le Markdown en blocs" do
    blocks = Documents::Export::Blocks.read(markdown)
    expect(blocks.map { |block| block.class.name.demodulize }).to eq(%w[Heading Paragraph List List Quote Table Code Rule])
    expect(blocks[1].runs.map(&:text).join).to end_with("💫\nà la ligne")
    expect(blocks[2].items.map(&:checked)).to eq([false, true])
    expect(blocks[3]).to have_attributes(ordered: true, start: 3)
  end

  it "reprend les images rangées avec un document, et le nom des autres" do
    document = DocumentFile.create!(name: "Plan.md", file: { io: StringIO.new("# Plan"), filename: "Plan.md", content_type: "text/markdown", identify: false })
    document.images.attach(io: Rails.root.join("spec/fixtures/files/capture.png").open, filename: "capture.png", content_type: "image/png")
    text = "Avant ![Le plan](/documents/fichiers/#{document.id}/images/#{document.images.first.blob_id}) après\n\n![Ailleurs](https://exemple.be/a.png)"

    blocks = Documents::Export::Blocks.read(text)
    expect(blocks.map { |block| block.class.name.demodulize }).to eq(%w[Paragraph Image Paragraph Paragraph])
    expect(blocks.last.runs.map(&:text)).to eq(["[Image : Ailleurs]"])

    entries = odt(text)
    expect(entries.keys).to include("Pictures/image1.png")
    expect(entries["META-INF/manifest.xml"]).to include("Pictures/image1.png")
    expect(Nokogiri::XML(entries["content.xml"], &:strict).at_xpath("//draw:image/@xlink:href").value).to eq("Pictures/image1.png")
    expect(Documents::Export::Pdf.new(text, title: "Plan").render).to include("/Subtype /Image")
  end

  it "écrit un ODT lisible, son type en premier" do
    file = Documents::Export::Odt.new(markdown, title: "Accueil").render
    expect(file.byteslice(30, 47)).to eq("mimetypeapplication/vnd.oasis.opendocument.text")

    entries = odt(markdown)
    content = Nokogiri::XML(entries["content.xml"], &:strict)
    expect(%w[styles.xml meta.xml META-INF/manifest.xml].map { |name| Nokogiri::XML(entries[name], &:strict).root.name }).to eq(%w[document-styles document-meta manifest])
    expect(content.at_xpath("//text:h[@text:outline-level='1']").text).to eq("Accueil & visite")
    expect(content.at_xpath("//text:a/@xlink:href").value).to eq("https://www.les4sources.be")
    expect(content.xpath("//text:list-item").size).to eq(4)
    expect(content.at_xpath("//text:list-item[@text:start-value='3']")).to be_present
    expect(content.at_xpath("//table:table-cell[@table:number-columns-spanned='2']").text).to eq("Toute la largeur")
  end

  it "écrit un PDF, même vide ou avec un texte plus long qu'une page dans un tableau" do
    long = "| A | B |\n| --- | --- |\n| #{'mot ' * 4000} | b |\n"
    [markdown, "", long, "- \n- a", "```\n```", "| a |\n| --- |"].each do |text|
      expect(Documents::Export::Pdf.new(text, title: "Accueil 💫").render).to start_with("%PDF")
      expect { odt(text) }.not_to raise_error
    end
  end
end
