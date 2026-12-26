require "prawn"
require "prawn/table"

module Retreats
  # Le devis en PDF, une page A4 à la charte des 4 Sources, d'après le document
  # figé du `RetreatQuote`. `Workshops::QuotePdf` en reprend la mise en page. Au VOUVOIEMENT, comme tout le formulaire.
  class QuotePdf
    # L'émetteur, tel qu'à la Banque-Carrefour des Entreprises : les séjours sont
    # ceux de la Fondation, exemptée de TVA.
    ISSUER = {
      name: "Les 4 Sources, fondation privée",
      address: ["Fonds d'Ahinvaux 1", "5530 Yvoir, Belgique"],
      company_number: "BE 0508.977.707", phone: "+32 (0)490 46 77 10",
      email: "sejours@les4sources.be", site: "www.les4sources.be"
    }.freeze
    TERMS_URL = "https://www.les4sources.be/sejours/conditions".freeze

    CLOSING_HEIGHT = 190

    FOREST = "0B3D3A"
    EMBER = "C47A3D"
    INK = "1F2A28"
    SOFT = "5F6B67"
    LINE = "E4DCCB"
    SAND = "F7F2E9"
    TINT = "E6EEE9"
    # Polices de la charte en TTF (Prawn ne lit pas le woff2) et logo sans
    # transparence (la séparer, en Ruby, prend une seconde).
    ASSETS = Rails.root.join("lib/pdf_assets")
    private_constant :CLOSING_HEIGHT, :FOREST, :EMBER, :INK, :SOFT, :LINE, :SAND, :TINT, :ASSETS

    def initialize(quote)
      @quote = quote
      @document = quote.document.deep_symbolize_keys
    end

    def render
      @pdf = Prawn::Document.new(page_size: "A4", margin: [30, 48, 44, 48], info: {
        Title: "Devis #{@quote.number}", Author: ISSUER[:name], CreationDate: @quote.created_at.to_time
      })
      load_fonts
      header
      parties
      stay
      lines
      totals
      conditions
      signature
      footer
      @pdf.render
    end

    private

    def load_fonts
      @pdf.font_families.update(
        "Texte" => { normal: ASSETS.join("be-vietnam-pro-regular.ttf").to_s, bold: ASSETS.join("be-vietnam-pro-semibold.ttf").to_s },
        "Titre" => { normal: ASSETS.join("fraunces-semibold.ttf").to_s }
      )
      @pdf.font "Texte", size: 9
      @pdf.default_leading 2
      @pdf.fill_color INK
      @pdf.stroke_color LINE
    end

    def header
      top = @pdf.cursor
      @pdf.image ASSETS.join("logo.png").to_s, at: [0, top], height: 52
      @pdf.bounding_box([64, top - 4], width: 220) do
        text "<b>#{ISSUER[:name]}</b>"
        text ISSUER[:address].join("\n"), color: SOFT
        text "N° d'entreprise #{ISSUER[:company_number]}", color: SOFT
      end
      @pdf.bounding_box([@pdf.bounds.width - 210, top - 2], width: 210) do
        @pdf.font("Titre", size: 26) { text "Devis", align: :right, color: FOREST }
        text "<b>#{@quote.number}</b>", align: :right
        text "Date : #{date(@quote.issued_on)}", align: :right, color: SOFT
        text "Valable jusqu'au #{date(@quote.valid_until)}", align: :right, color: SOFT
      end
      @pdf.move_cursor_to top - 84
    end

    def parties
      client = @document[:client]
      left = ["<b>#{escape(client[:name])}</b>", *Array(client[:address]).compact_blank.map { |line| escape(line) },
              ("N° de TVA #{escape(client[:vat])}" if client[:vat])].compact
      right = ["<b>#{escape(client[:contact])}</b>", escape(client[:email]), escape(client[:phone])].compact_blank
      @pdf.table([[label("Client", left), label("Personne de contact", right)]], width: @pdf.bounds.width) do |table|
        table.cells.style(inline_format: true, borders: [], background_color: SAND, padding: [8, 14, 10, 14], leading: 2)
        table.columns(0).width = @pdf.bounds.width / 2
      end
      @pdf.move_down 10
    end

    def stay
      @pdf.font("Titre", size: 15) { text @document[:title], color: FOREST }
      text "#{@document[:dates]}\n#{@document[:hours]}  ·  #{@document[:group]}", color: INK
      @pdf.move_down 10
    end

    def lines
      rows = @document[:lines].map do |line|
        ["<b>#{escape(line[:label])}</b>\n<color rgb='#{SOFT}'>#{escape(line[:detail])}</color>",
         "#{line[:quantity]} #{line[:unit]}", euros(line[:unit_cents]), "0 %", euros(line[:amount_cents])]
      end
      table_width = @pdf.bounds.width
      @pdf.table([["Désignation", "Quantité", "Prix unitaire", "TVA", "Montant"], *rows], header: true, width: table_width,
                 column_widths: { 1 => 78, 2 => 70, 3 => 34, 4 => 70 }) do |table|
        table.cells.style(inline_format: true, borders: [:bottom], border_color: LINE, border_width: 0.75, padding: [4, 8, 5, 8], leading: 1)
        table.columns(1..4).align = :right
        table.row(0).style(background_color: FOREST, text_color: "FFFFFF", borders: [], font_style: :bold, size: 8.5)
      end
      @pdf.move_down 10
    end

    def totals
      rows = [["Total hors TVA", euros(@document[:total_cents])], ["TVA 0 %", euros(0)],
              ["Total TVA comprise", euros(@document[:total_cents])], ["Soit par personne", euros(@document[:per_person_cents])]]
      @pdf.table(rows, position: :right, column_widths: [150, 90]) do |table|
        table.cells.style(borders: [], padding: [2, 8, 3, 8])
        table.columns(1).align = :right
        table.row(2).style(background_color: TINT, text_color: FOREST, font_style: :bold, size: 11, padding: [5, 8, 6, 8])
        table.row(3).text_color = SOFT
      end
      @pdf.move_down 4
      text "Fondation exemptée de TVA. Montants en euros.", align: :right, color: SOFT, size: 8
      @pdf.move_down 2
    end

    # Conditions et signature restent ensemble : jamais une puce orpheline.
    def conditions
      @pdf.start_new_page if @pdf.cursor < CLOSING_HEIGHT
      @pdf.font("Titre", size: 12) { text "Conditions", color: FOREST }
      @pdf.move_down 2
      condition_texts.each do |line|
        @pdf.indent(10) do
          @pdf.fill_color EMBER
          @pdf.fill_circle [-6, @pdf.cursor - 6], 1.5
          @pdf.fill_color INK
          text line, size: 8, leading: 1
        end
        @pdf.move_down 1
      end
      @pdf.move_down 6
    end

    def condition_texts
      deposit = @document[:overnight] ? "du logement et de la salle" : "de la salle"
      [
        "<b>Disponibilité :</b> ce devis ne bloque pas de dates. Elles sont à vous dès que nous confirmons votre réservation et que l'acompte est versé.",
        ("<b>Dates :</b> le prix est une estimation, le temps de fixer vos dates ensemble." if @document[:flexible]),
        "<b>Acompte :</b> #{euros(@document[:deposit_cents])} à la confirmation, soit 50 % #{deposit}. Le solde se règle sur facture, émise après votre venue.",
        ("<b>Caution :</b> #{euros(@document[:caution_cents])} pour le matériel de disc-golf, hors total, rendue au retour du matériel." if @document[:caution_cents].to_i.positive?),
        cancellation,
        "<b>Conditions générales :</b> <link href='#{TERMS_URL}'><u>#{TERMS_URL.delete_prefix('https://')}</u></link>"
      ].compact
    end

    # Résumé de l'article 3 des conditions générales du site.
    def cancellation
      lodging = @document[:overnight]
      late = lodging ? "de 5 à 15 jours, 50 % du logement est remboursé et l'acompte de la salle reste dû ; moins de 5 jours, rien n'est remboursé, sauf force majeure." : "ensuite, l'acompte reste dû."
      "<b>Annulation :</b> plus de 15 jours avant votre venue, remboursement intégral ; #{late}"
    end

    def signature
      height = 58
      top = @pdf.cursor
      @pdf.stroke_rounded_rectangle [0, top], @pdf.bounds.width, height, 6
      @pdf.bounding_box([14, top - 10], width: @pdf.bounds.width - 28) do
        text "<b>Bon pour accord</b>"
        text "Date, nom, fonction et signature. À renvoyer à #{ISSUER[:email]}.", color: SOFT, size: 8
      end
      @pdf.move_cursor_to top - height
    end

    def footer
      identity = [ISSUER[:name], ISSUER[:company_number], ISSUER[:phone], ISSUER[:email], ISSUER[:site]].join("  ·  ")
      options = { at: [0, -16], width: @pdf.bounds.width, align: :center, size: 7.5, color: SOFT }
      @pdf.number_pages identity, options
      @pdf.number_pages "<page> / <total>", options.merge(align: :right) if @pdf.page_count > 1
    end

    def text(content, **options) = @pdf.text(content, inline_format: true, **options)
    def label(title, lines) = "<font size='8'><color rgb='#{EMBER}'><b>#{title}</b></color></font>\n#{lines.join("\n")}"

    # Les textes tapés par le client passent par le format en ligne de Prawn.
    def escape(value) = value.to_s.gsub("&", "&amp;").gsub("<", "&lt;").gsub(">", "&gt;")
    def date(value) = I18n.l(value, format: "%-d %B %Y")

    # Espaces ordinaires : la police n'a pas l'espace fine des milliers.
    def euros(cents)
      ActiveSupport::NumberHelper.number_to_currency(cents.to_i / 100.0, unit: "€", format: "%n %u", separator: ",", delimiter: "\u00a0", precision: 2)
    end
  end
end
