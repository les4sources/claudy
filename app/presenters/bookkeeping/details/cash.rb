module Bookkeeping
  module Details
    # Des lignes de banque ou de caisse : celles d'un compte, d'une période,
    # d'un relevé importé, ou qui attendent leur affectation.
    # `inverse=1` : le montant de l'écran les retranche.
    class Cash < Base
      SIDES = { "entrees" => "Entrées", "sorties" => "Sorties" }.freeze

      private

      def title
        return "Lignes à affecter" if params[:statut] == "a-affecter"
        return "Lignes pas encore au grand livre" if params[:non_passees] == "1"

        SIDES[params[:sens]] || "Lignes de trésorerie"
      end

      def over
        dates = [params[:du].presence && "du #{long_date(day(:du))}", params[:au].presence && "au #{long_date(day(:au))}"].compact.join(" ").presence
        [accounts&.map(&:name)&.join(", "), statement&.label, dates, (month_name(month) if month)].compact_blank.join(" · ")
      end

      def accounts = @accounts ||= (CashAccount.where(id: ids(:comptes)).order(:name).to_a if ids(:comptes).any?)
      def statement = @statement ||= (CodaStatement.find(params[:releve]) if params[:releve].present?)
      def sign = params[:inverse] == "1" ? -1 : 1

      def build_rows
        if month.nil? && scope.count > LONG_LIST
          sums = scope.group(Arel.sql("DATE_TRUNC('month', cash_entries.entry_date)::date")).sum(:amount_cents)
          return month_rows(sums.transform_values { |cents| cents.to_i * sign })
        end

        scope.includes(:cash_account).order(:entry_date, :id).map do |entry|
          row(key: entry.id, date: entry.entry_date, label: entry.counterparty_name.presence || entry.label, cents: entry.amount_cents * sign,
              sub: [(entry.label if entry.counterparty_name.present?), entry.communication, (entry.cash_account.name unless accounts&.one?)].compact_blank.uniq.join(" · "),
              url: view.entity_open_path(view.finance_cash_entry_path(entry)))
        end
      end

      def scope
        @scope ||= begin
          list = CashEntry.all
          list = list.where(cash_account_id: ids(:comptes)) if ids(:comptes).any?
          list = list.where(cash_account_id: CashAccount.where(kind: params[:nature]).select(:id)) if params[:nature].present?
          list = list.where(entry_date: day(:du)..) if params[:du].present?
          list = list.where(entry_date: ..day(:au)) if params[:au].present?
          list = list.where(entry_date: month_range) if month
          list = list.incoming if params[:sens] == "entrees"
          list = list.outgoing if params[:sens] == "sorties"
          list = list.where(statement_filter) if statement
          list = list.where.not(id: JournalEntry.where(source_type: "CashEntry").select(:source_id)) if params[:non_passees] == "1"
          by_status(list)
        end
      end

      # Une ligne exclue n'est pas un mouvement ; `statut=toutes` la garde.
      def by_status(list)
        case params[:statut]
        when "a-affecter" then list.pending
        when "toutes" then list
        else list.where.not(status: "excluded")
        end
      end

      # La référence externe d'une ligne importée nomme son relevé.
      def statement_filter
        ["external_ref LIKE ? OR external_ref LIKE ?", "CODA-S#{statement.id}-%", "BEOBANK-S#{statement.id}-%"]
      end
    end
  end
end
