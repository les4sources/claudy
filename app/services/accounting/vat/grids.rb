module Accounting
  module Vat
    # Les grilles de la déclaration périodique, en centimes. Elles s'additionnent
    # pièce par pièce (`add`) ; les totaux et le solde s'en déduisent.
    class Grids
      LABELS = {
        "00" => "Opérations sous régime particulier ou exemptées sans déduction",
        "01" => "Opérations taxées à 6 %",
        "02" => "Opérations taxées à 12 %",
        "03" => "Opérations taxées à 21 %",
        "44" => "Services à des assujettis de l'Union européenne",
        "45" => "TVA due par le cocontractant",
        "46" => "Livraisons de biens dans l'Union européenne",
        "47" => "Autres opérations exemptées et à l'étranger",
        "48" => "Notes de crédit sur les grilles 44 et 46",
        "49" => "Notes de crédit sur les autres opérations",
        "81" => "Marchandises et matières",
        "82" => "Services et biens divers",
        "83" => "Biens d'investissement",
        "84" => "Notes de crédit reçues sur les grilles 86 et 88",
        "85" => "Autres notes de crédit reçues",
        "86" => "Biens achetés dans l'Union européenne",
        "87" => "Autres achats dont nous devons la TVA",
        "88" => "Services reçus de l'Union européenne",
        "54" => "TVA sur les grilles 01, 02 et 03",
        "55" => "TVA sur les grilles 86 et 88",
        "56" => "TVA sur la grille 87",
        "57" => "TVA sur les importations avec report",
        "61" => "Régularisations en faveur de l'État",
        "63" => "TVA à reverser sur les notes de crédit reçues",
        "59" => "TVA déductible",
        "62" => "Régularisations en notre faveur",
        "64" => "TVA à récupérer sur les notes de crédit émises"
      }.freeze

      SECTIONS = {
        "Ce que nous avons vendu, hors TVA" => %w[00 01 02 03 44 45 46 47 48 49],
        "Ce que nous avons acheté, hors TVA" => %w[81 82 83 84 85 86 87 88],
        "TVA due" => %w[54 55 56 57 61 63],
        "TVA déductible" => %w[59 62 64]
      }.freeze

      DUE = SECTIONS.fetch("TVA due")
      DEDUCTIBLE = SECTIONS.fetch("TVA déductible")

      def initialize(cents = {})
        @cents = Hash.new(0).merge!(cents.to_h.transform_keys(&:to_s).transform_values(&:to_i))
      end

      def [](grid) = @cents[grid]
      def to_h = @cents.reject { |_, cents| cents.zero? }

      def add(other)
        other.to_h.each { |grid, cents| @cents[grid] += cents }
        self
      end

      def due_cents = DUE.sum { |grid| @cents[grid] }
      def deductible_cents = DEDUCTIBLE.sum { |grid| @cents[grid] }

      # Positif : à payer (grille 71). Négatif : à récupérer (grille 72).
      def balance_cents = due_cents - deductible_cents

      # Intervat refuse une grille négative : c'est une correction à passer
      # autrement (note de crédit, régularisation).
      def negative = to_h.select { |_, cents| cents.negative? }.keys
    end
  end
end
