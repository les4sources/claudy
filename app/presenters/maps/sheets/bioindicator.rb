module Maps
  module Sheets
    # Un relevé de plantes bio-indicatrices. L'analyse, écrite par l'API agent,
    # se lit ici ; le relevé (photos, date, notes) se modifie.
    class Bioindicator < Base
      CAUTION = "Diagnostic établi par Claude d’après les photos : une hypothèse à confirmer sur le terrain et par les analyses de sol.".freeze

      def to_h
        lng, lat = Array(record.geometry.to_h["coordinates"])
        {
          kind: "bioindicator",
          id: id,
          can_edit: can_edit,
          url: persisted? ? view.map_bioindicator_path(record) : view.map_bioindicators_path,
          remove_url: (view.map_feature_path(record) if persisted?),
          point: { lat: lat, lng: lng },
          title: persisted? ? record.bioindicator_title : "Nouveau relevé",
          values: { observed_on: record.properties.to_h["observed_on"].to_s, description: record.description_i18n.to_h["fr"].to_s },
          today: Date.current.iso8601,
          status: (status if persisted?),
          analysis: (analysis if record.analysis),
          photos: photos(alt: record.display_name || "Relevé bio-indicatrices"),
          accept: "image/jpeg,image/png",
          audit: persisted? ? audit("Relevé pris") : []
        }
      end

      private

      def status
        analyzed_on = record.analysis&.dig("analyzed_on").presence
        {
          agronomy: record.analysis_agronomy,
          pending: record.to_analyze?,
          label: record.to_analyze? ? "À analyser" : (BioindicatorVocabulary::AGRONOMY[record.analysis_agronomy] || "Analysé"),
          detail: if record.to_analyze?
                    record.analysis ? "Nouvelle analyse demandée ; la précédente reste ci-dessous." : "Claude l’analysera à la prochaine demande."
                  elsif analyzed_on
                    "Analysé le #{day(Date.iso8601(analyzed_on))}"
                  end,
          request_url: (view.request_analysis_map_bioindicator_path(record) if record.bioindicator_status == "analyzed")
        }
      end

      def analysis
        analysis = record.analysis
        sheets = record.analysis_species_sheets
        {
          summary: analysis["summary"],
          indicators: record.analysis_indicators.map do |indicator|
            strength = indicator[:strength].clamp(1, 3)
            { key: indicator[:key], label: indicator[:label], strength: strength, strength_label: BioindicatorVocabulary::STRENGTHS[strength] }
          end,
          advice: analysis["advice"].presence,
          species: record.analysis_species.map { |seen| species(seen, sheets[seen["species_id"]]) },
          caution: analysis["caution"].presence || CAUTION
        }
      end

      def species(seen, sheet)
        confidence = MapFeatureBioindicator::CONFIDENCES[seen["confidence"]]
        {
          name: seen["name"],
          latin_name: seen["latin_name"].presence,
          detail: [MapFeatureBioindicator::ABUNDANCES[seen["abundance"]], ("identification #{confidence.downcase}" if confidence)].compact.join(" · "),
          note: seen["note"].presence,
          agronomy: sheet&.agronomy,
          facts: sheet ? species_facts(sheet) : []
        }
      end

      def species_facts(sheet)
        [
          ["Caractères indicateurs", sheet.indicator_traits],
          ["Biotope primaire", sheet.biotope_primary],
          ["Biotope secondaire", sheet.biotope_secondary],
          ["Agronomie", sheet.agronomy_label],
          ["Écologie", sheet.ecology_label],
          ["Notes", sheet.notes]
        ].filter_map { |label, value| { label: label, value: value } if value.present? }
      end
    end
  end
end
