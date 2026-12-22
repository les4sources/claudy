module Accounting
  module Vat
    # La déclaration d'un trimestre pour une structure : ses pièces et ses
    # grilles. Déposée, elle rend ce qui a été déposé. Ouverte, elle prend les
    # pièces datées du trimestre, plus celles arrivées trop tard pour les
    # trimestres déjà déposés (seulement si c'est le prochain à déposer).
    class Period
      attr_reader :entity, :quarter

      def initialize(entity:, quarter:, returns: nil)
        @entity = entity
        @quarter = quarter
        @returns = returns || VatReturn.where(legal_entity: entity).chronological.to_a
      end

      def filed = @filed ||= @returns.find { |r| r.period_start == quarter.starts_on }
      def filed? = filed.present?

      def operations
        @operations ||= begin
          reader = Reader.new(entity)
          reader.operations(reader.scope.where(id: filed? ? filed.journal_entry_ids : own_ids + late_ids), late_ids: late_ids.to_set)
        end
      end

      def grids = filed? ? filed.computed : computed_grids
      def computed_grids = @computed_grids ||= operations.reduce(Grids.new) { |sum, operation| sum.add(operation.grids) }
      def pending = operations.select(&:needs)

      # Les écritures à figer au dépôt : toutes celles qu'on a lues, y compris
      # une pièce et sa contre-passation qui se sont effacées.
      def entry_ids = (own_ids + late_ids).uniq

      # Le premier trimestre à déposer après le dernier déposé.
      def next_to_file? = @returns.any? && quarter.starts_on == @returns.last.period_end + 1

      # Ce que la banque et la caisse ont payé ou reçu directement dans un
      # compte de charge ou de produit : aucune pièce, donc aucune TVA comptée.
      def without_document
        lines = JournalLine.joins(:journal_entry, :general_account)
                           .where(journal_entries: { legal_entity_id: entity.id, journal: %w[bank cash], reversal_of_id: nil,
                                                     entry_date: quarter.starts_on..quarter.ends_on })
                           .where.not(journal_entry_id: JournalEntry.where.not(reversal_of_id: nil).select(:reversal_of_id))
        {
          purchases_cents: lines.where("general_accounts.code LIKE '60%' OR general_accounts.code LIKE '61%'").sum("debit_cents - credit_cents").to_i,
          sales_cents: lines.where("general_accounts.code LIKE '70%'").sum("credit_cents - debit_cents").to_i
        }
      end

      private

      def own_ids
        @own_ids ||= Reader.new(entity).scope.where(entry_date: quarter.starts_on..quarter.ends_on).where.not(id: already_filed).pluck(:id)
      end

      def late_ids
        return [] if filed? || !next_to_file?

        @late_ids ||= @returns.flat_map do |past|
          Reader.new(entity).scope.where(entry_date: past.period_start..past.period_end).where.not(id: already_filed).pluck(:id)
        end
      end

      def already_filed = @already_filed ||= @returns.reject { |r| r == filed }.flat_map(&:journal_entry_ids)
    end
  end
end
