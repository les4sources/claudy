# Les erreurs d'une note refusée, rangées sur la bonne ligne du formulaire React
# (`lines.2.amount`). Rails les donne sans dire laquelle : on suit l'ordre des
# lignes envoyées.
module ExpenseReports
  class LineErrors
    MESSAGES = {
      spent_on: [:spent_on, "Indique la date."],
      label: [:label, "Dis ce que c’était."],
      amount_cents: [:amount, "Indique un montant plus grand que zéro."],
      amount: [:amount, "Indique un montant plus grand que zéro."],
      distance_km: [:distance, "Indique les kilomètres du trajet."],
      receipt: [:receipt, "Dépose le ticket ou la facture, ou coche « Fourni sur papier »."]
    }.freeze

    def initialize(report:, submitted:)
      @report = report
      @submitted = submitted
    end

    def to_h
      errors = report_errors
      each_line do |line, index|
        line.errors.each do |error|
          field, message = MESSAGES.fetch(error.attribute) { [:base, error.full_message] }
          # Sans kilomètres, le montant manque aussi : une seule chose à dire.
          next if field == :amount && line.mileage?

          errors["lines.#{index}.#{field}"] ||= message
        end
      end
      errors.presence || { "base" => @report.errors.full_messages.to_sentence }
    end

    private

    def report_errors
      @report.errors.reject { |error| error.attribute.to_s.start_with?("expense_lines") }.to_h do |error|
        # Une association manquante se dit sous sa liste.
        case error.attribute
        when :human then ["human_id", "Choisis à qui on doit cet argent."]
        when :legal_entity then ["legal_entity_id", "Choisis la structure qui le doit."]
        else [error.attribute.to_s, error.full_message]
        end
      end
    end

    # Une ligne connue se retrouve par son id ; les nouvelles, dans l'ordre. Une
    # ligne neuve sans libellé n'a pas été construite (`reject_if`).
    def each_line
      lines = @report.expense_lines.to_a
      fresh = lines.select(&:new_record?)
      @submitted.each_with_index do |attributes, index|
        line = if attributes[:id].present? then lines.find { |candidate| candidate.id == attributes[:id].to_i }
               elsif attributes[:label].present? then fresh.shift
               end
        yield line, index if line
      end
    end
  end
end
