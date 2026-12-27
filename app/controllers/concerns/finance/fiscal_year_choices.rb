module Finance
  # Le choix d'un exercice, toutes structures confondues : la fondation d'abord,
  # puis par nom, l'exercice le plus récent en tête.
  module FiscalYearChoices
    extend ActiveSupport::Concern

    private

    def load_fiscal_years
      @years = FiscalYear.includes(:legal_entity).sort_by do |year|
        [year.legal_entity.form == "foundation" ? 0 : 1, year.legal_entity.name, -year.starts_on.jd]
      end
    end

    def fiscal_year_choices
      @years.map { |year| { value: year.id.to_s, label: "#{year.legal_entity.name} · #{year.label}#{' (clôturé)' if year.closed?}" } }
    end
  end
end
