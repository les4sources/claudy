module Bookkeeping
  module Details
    # Les pièces derrière une grille de la déclaration, ou les grilles derrière
    # un total : `part` = « due », « deductible », « solde » ou un numéro.
    class Vat < Base
      TOTALS = { "due" => "TVA due", "deductible" => "TVA déductible", "solde" => "Solde à payer" }.freeze
      GRIDS = { "due" => Accounting::Vat::Grids::DUE, "deductible" => Accounting::Vat::Grids::DEDUCTIBLE }.freeze

      private

      def asked = params[:part].to_s
      def entity = @entity ||= LegalEntity.find(params[:structure])
      def quarter = @quarter ||= Accounting::Vat::Quarter.parse(params[:trimestre]) || raise(ActiveRecord::RecordNotFound)
      def period = @period ||= Accounting::Vat::Period.new(entity: entity, quarter: quarter)

      def title = TOTALS[asked] || "Grille #{asked} · #{Accounting::Vat::Grids::LABELS.fetch(asked) { raise ActiveRecord::RecordNotFound }}"
      def over = "#{entity.name} · #{quarter.label}"
      def note = ("Trimestre déposé : les pièces sont celles qui ont été figées au dépôt." if period.filed?)
      def link = { label: "Ouvrir la déclaration", url: view.finance_vat_return_path(quarter.key, legal_entity_id: entity.id) }

      def build_rows
        if asked == "solde"
          return [row(key: "due", label: TOTALS["due"], cents: period.grids.due_cents, detail: narrower(part: "due")),
                  row(key: "deductible", label: "#{TOTALS['deductible']}, à retrancher", cents: -period.grids.deductible_cents,
                      detail: narrower(part: "deductible"), minus: true)]
        end

        GRIDS.key?(asked) ? grid_rows : operation_rows
      end

      def grid_rows
        GRIDS.fetch(asked).reject { |grid| period.grids[grid].zero? }.map do |grid|
          row(key: grid, label: "#{grid} · #{Accounting::Vat::Grids::LABELS.fetch(grid)}", cents: period.grids[grid], detail: narrower(part: grid))
        end
      end

      def operation_rows
        period.operations.filter_map do |operation|
          cents = operation.grids[asked]
          next if cents.zero?

          row(key: operation.entry.id, date: operation.entry.entry_date, label: operation.entry.label,
              sub: [operation.entry.reference, operation.third_party&.name].compact.join(" · "), entry_id: operation.entry.id, cents: cents)
        end
      end
    end
  end
end
