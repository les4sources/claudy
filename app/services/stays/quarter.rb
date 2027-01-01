module Stays
  # Le trimestre affiché par la liste des séjours, et le nombre de séjours de
  # chaque trimestre de son année, filtres compris.
  class Quarter
    # Toute entrée fantaisiste retombe sur le trimestre courant.
    def self.from_params(params, filter:)
      year    = params[:year].to_i
      quarter = params[:quarter].to_i
      valid   = year.between?(2000, 2100) && quarter.between?(1, 4)

      new(first_day: valid ? Date.new(year, (quarter * 3) - 2, 1) : Date.current.beginning_of_quarter, filter: filter)
    end

    attr_reader :first_day

    def initialize(first_day:, filter:)
      @first_day = first_day
      @filter = filter
    end

    # Ses séjours, PLUS ceux sans date d'arrivée : ils n'appartiennent à aucun
    # trimestre et disparaîtraient sinon complètement de la liste.
    def stays
      Stay.where(arrival_date: first_day..first_day.end_of_quarter).or(Stay.where(arrival_date: nil))
    end

    # => { 1 => 12, 2 => 151, 3 => 102, 4 => 41 } pour toute l'année.
    # Les comptes suivent les filtres actifs : un trimestre sans séjour filtré
    # s'éteint, au lieu d'annoncer un nombre qui mènerait à une liste vide.
    def counts
      scope = @filter.apply_scopes(Stay.where(arrival_date: first_day.all_year))
      return counts_with_balance(scope) if @filter.balance_due?

      scope.group(Arel.sql("EXTRACT(QUARTER FROM arrival_date)")).count.transform_keys(&:to_i)
    end

    private

    # Le solde ne se compte pas en SQL (cf. `Stays::IndexFilter`) : on calcule
    # les montants de l'année en lot, une requête de paiements pour toutes.
    def counts_with_balance(scope)
      stays   = scope.includes(*IndexFilter::AMOUNT_PRELOADS).to_a
      amounts = IndexAmounts.new(stays).call
      stays.select { |stay| @filter.keep?(stay, amounts[stay.id]) }
           .group_by { |stay| ((stay.arrival_date.month - 1) / 3) + 1 }
           .transform_values(&:size)
    end
  end
end
