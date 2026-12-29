module Bookkeeping
  module Details
    # Les écritures derrière une somme lue au grand livre. `colonne` dit
    # laquelle, dans les mots d'une balance :
    #
    #   * `report`     le solde avant `du` ;
    #   * `debit`, `credit`, `mouvement` : du `du` au `au` ;
    #   * `solde`      le report et les mouvements, au soir de `au`.
    #
    # Le report suit `Accounting::Balances`, comme les écrans. `du=exercice` :
    # chaque structure part du début de son exercice (la balance tiers).
    # `sens=credit` : un montant montré positif quand il est au crédit.
    # `journaux`, `vivantes=1` (ni contre-passée, ni contre-passation) et
    # `cloture` (l'exercice dont on lit les écritures de clôture) resserrent.
    class Ledger < Base
      COLUMNS = { "report" => "Report", "debit" => "Débit", "credit" => "Crédit", "mouvement" => "Mouvements", "solde" => "Solde" }.freeze
      GROUPS = %w[compte pole tiers].freeze
      NATURES = { %w[6] => "Charges", %w[7] => "Produits", %w[6 7] => "Produits et charges" }.freeze

      private

      def column = COLUMNS.key?(params[:colonne]) ? params[:colonne] : "mouvement"

      def title
        return account.to_s if account

        party&.name || team&.name || nature || "Écritures"
      end

      def nature
        return "Sans tiers" if params[:tiers] == "aucun"
        return "Non affecté à un pôle" if params[:pole] == "aucun"
        return "Comptes #{ids(:codes).join(', ')}" if ids(:codes).any?

        NATURES[ids(:classes)]
      end

      def over
        [when_label, (month_name(month) if month), (party&.name if account), (team&.name if account),
         (NATURES[ids(:classes)] unless account), entity_names].compact_blank.join(" · ")
      end

      def when_label
        starts = entities.map { |entity| start_of(entity) }.uniq
        case column
        when "report" then "Solde avant le #{long_date(starts.min)}"
        when "solde" then "Solde au #{long_date(last_day)}"
        else "#{COLUMNS.fetch(column)} #{period_label(starts.min, last_day)}"
        end
      end

      def entity_names = ids(:structures).any? ? entities.map(&:name).join(", ") : "Toutes les structures"

      # Le grand livre du compte : avec son solde qui court et ses filtres.
      def link
        return unless account && !month && column != "report" && entities.map { |entity| start_of(entity) }.uniq.one?

        { label: "Ouvrir le grand livre",
          url: view.finance_ledger_path({ general_account_id: account.id, legal_entity_id: (entities.first.id if entities.one?),
                                          third_party_id: params[:tiers] == "aucun" ? "none" : party&.id,
                                          from: start_of(entities.first), to: last_day }.compact) }
      end

      def entities
        @entities ||= begin
          scope = LegalEntity.ordered.includes(:fiscal_years)
          ids(:structures).any? ? scope.where(id: ids(:structures)).to_a : scope.to_a
        end
      end

      def last_day = @last_day ||= day(:au)

      def start_of(entity)
        return day(:du) unless params[:du] == "exercice"

        entity.fiscal_year_for(last_day)&.starts_on || last_day.beginning_of_year
      end

      def account
        return @account if defined?(@account)

        @account = ids(:comptes).one? ? GeneralAccount.with_deleted { GeneralAccount.find(ids(:comptes).first) } : nil
      end

      def party = @party ||= (ThirdParty.find(params[:tiers]) if params[:tiers].present? && params[:tiers] != "aucun")
      def team = @team ||= (Team.find(params[:pole]) if params[:pole].present? && params[:pole] != "aucun")

      def build_rows
        return [] if entities.empty?

        case grouping
        when "compte" then account_rows
        when "pole" then team_rows
        when "tiers" then party_rows
        else opening_row + movement_rows
        end
      end

      # Demandé par l'écran, sinon par compte dès qu'il y en a plusieurs.
      def grouping
        return params[:par] if GROUPS.include?(params[:par])

        "compte" if account.nil? && sums_by(:general_account_id).keys.many?
      end

      def account_rows
        sums = sums_by(:general_account_id)
        accounts = GeneralAccount.with_deleted { GeneralAccount.where(id: sums.keys).ordered.to_a }
        accounts.filter_map { |item| group_row(item.id, item.to_s, sums[item.id], comptes: item.id) }
      end

      def team_rows
        named_rows(sums_by(:team_id), Team, :pole, "Non affecté à un pôle")
      end

      def party_rows
        named_rows(sums_by(:third_party_id), ThirdParty, :tiers, "(sans tiers)").sort_by { |row| -row[:cents].abs }
      end

      def named_rows(sums, model, filter, missing)
        names = model.where(id: sums.keys.compact).pluck(:id, :name).to_h
        sums.sort_by { |id, _| [id ? 0 : 1, names[id].to_s.downcase] }.filter_map do |id, cents|
          group_row(id || "aucun", id ? names.fetch(id, "n° #{id}") : missing, cents, filter => id || "aucun")
        end
      end

      def group_row(key, label, cents, **filter)
        row(key: key, label: label, cents: cents, detail: narrower(par: nil, **filter)) unless cents.zero?
      end

      # Un solde commence par son report, qui s'ouvre à son tour.
      def opening_row
        return [] unless column == "solde" && !month

        cents = sum_of(opening)
        return [] if cents.zero?

        [row(key: "report", label: "Report", sub: "le solde avant cette période", cents: cents, detail: narrower(colonne: "report"))]
      end

      def movement_rows
        scope = column == "report" ? opening : movements
        return lines(scope) if month || scope.count <= LONG_LIST

        month_rows(scope.group(Arel.sql("DATE_TRUNC('month', journal_entries.entry_date)::date")).sum(amount_sql).transform_values { |cents| cents.to_i * sign })
      end

      def lines(scope)
        scope = scope.where(amount_sql => 1..) if %w[debit credit].include?(column)
        records = scope.includes(:third_party, :team, journal_entry: :legal_entity).order("journal_entries.entry_date, journal_lines.id")
        records = records.includes(:general_account) unless account
        records.map { |line| line_row(line) }
      end

      def line_row(line)
        entry = line.journal_entry
        sub = [entry.reference, (line.label if line.label != entry.label), (line.third_party&.name unless party), (line.team&.name unless team),
               (entry.legal_entity.name if entities.many?)]
        row(key: line.id, date: entry.entry_date, label: entry.label, sub: sub.compact_blank.join(" · "), entry_id: entry.id,
            cents: { "debit" => line.debit_cents, "credit" => line.credit_cents }.fetch(column) { line.signed_cents * sign })
      end

      def amount_sql
        { "debit" => "journal_lines.debit_cents", "credit" => "journal_lines.credit_cents" }
          .fetch(column, "journal_lines.debit_cents - journal_lines.credit_cents")
      end

      def sign = params[:sens] == "credit" && !%w[debit credit].include?(column) ? -1 : 1
      def sum_of(scope) = scope.sum(amount_sql).to_i * sign

      # { valeur => centimes }, report compris quand la colonne en a un.
      def sums_by(attribute)
        @sums_by ||= {}
        @sums_by[attribute] ||= scopes.each_with_object(Hash.new(0)) do |scope, sums|
          scope.group("journal_lines.#{attribute}").sum(amount_sql).each { |key, cents| sums[key] += cents.to_i * sign }
        end
      end

      def scopes = { "report" => [opening], "solde" => [opening, movements] }.fetch(column, [movements])

      def opening
        @opening ||= filtered(entities.map { |entity| Accounting::Balances.new(entity).lines_before(start_of(entity)) }.reduce(:or))
      end

      def movements
        @movements ||= filtered(entities.map do |entity|
          JournalLine.joins(:journal_entry).where(journal_entries: { legal_entity_id: entity.id, entry_date: start_of(entity)..last_day })
        end.reduce(:or))
      end

      def filtered(scope)
        scope = scope.where(general_account_id: ids(:comptes)) if ids(:comptes).any?
        scope = scope.where(general_account_id: accounts_in_scope) if ids(:codes).any? || ids(:classes).any?
        scope = scope.where(team_id: team&.id) if params[:pole].present?
        scope = scope.where(third_party_id: party&.id) if params[:tiers].present?
        scope = scope.where(journal_entries: { entry_date: month_range }) if month
        scope = scope.where(journal_entries: { journal: ids(:journaux) }) if ids(:journaux).any?
        scope = scope.where(journal_entries: { source_type: "FiscalYear", source_id: params[:cloture] }) if params[:cloture].present?
        params[:vivantes] == "1" ? living(scope) : scope
      end

      def living(scope)
        scope.where(journal_entries: { reversal_of_id: nil })
             .where.not(journal_entry_id: JournalEntry.where.not(reversal_of_id: nil).select(:reversal_of_id))
      end

      # L'affectation du résultat (69/79) n'est ni une charge ni un produit :
      # une lecture par classe l'écarte, sauf `affectation=1` (la clôture).
      def accounts_in_scope
        scope = GeneralAccount.all
        scope = scope.where(klass: ids(:classes)) if ids(:classes).any?
        scope = scope.where(ids(:codes).map { "code LIKE ?" }.join(" OR "), *ids(:codes).map { |code| "#{GeneralAccount.sanitize_sql_like(code)}%" }) if ids(:codes).any?
        scope = scope.where.not(GeneralAccount::APPROPRIATION_SQL) if ids(:classes).any? && params[:affectation] != "1"
        scope.select(:id)
      end
    end
  end
end
