require "rails_helper"

RSpec.describe Word do
  let(:expected) do
    <<~MD
      # Accueil des bénévoles

      # Avant l’arrivée

      Prévenir **la cuisine** et *vite*, au plus tard à 9 h (50 €). Un_nom et 3 \\* 4 \\[ok] \\<b>.

      Voir [le plan d’accès](https://www.les4sources.be/venir)

      - Ouvrir le portail
      - Allumer le chauffage
    MD
  end

  %w[docx doc].each do |extension|
    it "lit titres, mise en forme, listes, liens et tableaux d'un .#{extension}" do
      text, images = described_class.to_markdown(file_fixture("accueil.#{extension}").binread)

      expect(text).to start_with(expected)
      expect(text).to include("1. Accueillir\n2. Visiter\n3. Manger")
      expect(text).to include("| Repas | Prix |\n| --- | --- |\n| Midi | 12 € |\n| Soir | 15 \\| 18 € |")
      expect(text).to include("Une ligne  \npuis l’autre", "\n\\- pas une liste\n")
      expect(images).to eq(1)
    end
  end

  it "refuse ce qui n'est pas un document Word" do
    expect { described_class.read("bonjour") }.to raise_error(Word::ReadError)
    expect { described_class.read("PK\x03\x04abc") }.to raise_error(Word::ReadError)
    expect { described_class.read(Word::OleFile::SIGNATURE + ("\0" * 600)) }.to raise_error(Word::ReadError)
  end

  it "ne perd pas la boucle sur un .doc tronqué" do
    content = file_fixture("accueil.doc").binread
    [2000, 6000, 12_000].each do |size|
      Timeout.timeout(5) { described_class.to_markdown(content[0, size]) }
    rescue Word::ReadError
      nil
    end
  end

  describe Word::MarkdownWriter do
    def paragraph(text, **) = Word::Paragraph.new(runs: [Word::Run.new(text: text)], **)

    def list(level, label: "%1.", key: 1) = Word::List.new(key: key, level: level, format: :number, label: label, start: 1)

    def write(*blocks) = described_class.new(Word::Document.new(blocks: blocks, notes: [], images: 0)).to_s

    it "reprend la numérotation après un paragraphe, et les sous-listes à zéro" do
      text = write(paragraph("un", list: list(0)), paragraph("a", list: list(1, label: "%2)")), paragraph("texte"),
                   paragraph("deux", list: list(0)), paragraph("a", list: list(1, label: "%2)")))
      expect(text).to eq("1. un\n   1. a\n\ntexte\n\n2. deux\n   1. a\n")
    end

    it "écrit en toutes lettres un numéro que Markdown ne connaît pas" do
      text = write(paragraph("Objet", heading: 2, list: list(0, label: "Article %1.")), paragraph("Siège", heading: 2, list: list(0, label: "Article %1.")))
      expect(text).to eq("## Article 1. Objet\n\n## Article 2. Siège\n")
    end

    it "fait des cases à cocher" do
      expect(write(paragraph("☐ Clés"), paragraph("☒ Draps"))).to eq("- [ ] Clés\n- [x] Draps\n")
    end

    it "sépare les cases d'un même paragraphe" do
      expect(write(paragraph("☐ Clés\n☐ Draps\npropres"))).to eq("- [ ] Clés\n- [ ] Draps  \n  propres\n")
    end

    it "traduit les signes de Wingdings" do
      expect(Word.signs("\u{F0A8}\u{F020}Clés \u{F0E0} Draps\u{F041}")).to eq("☐ Clés → Draps")
    end
  end
end
