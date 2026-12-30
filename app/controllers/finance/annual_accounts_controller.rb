module Finance
  # Comptabilité › États › Comptes annuels (revue expert-comptable du
  # 2026-10-20) : le bilan, le compte de résultats et l'affectation d'un
  # exercice au schéma abrégé de la BNB, en regard de l'exercice précédent.
  # Écran React (`app/frontend/pages/finance/annual_accounts/show.tsx`).
  class AnnualAccountsController < ::InertiaController
    include AccountingReactScreen
    open_to_entity_readers :show
    include FiscalYearChoices

    def show
      load_fiscal_years
      @year = params[:fiscal_year_id].present? ? FiscalYear.find(params[:fiscal_year_id]) : default_year
      # Un exercice aux comptes approuvés s'ouvre sur eux ; `lecture=grand_livre`
      # relit les écritures de Claudy.
      @accounts = @year && Accounting::AnnualAccounts.new(@year, ledger: ledger_reading?)

      respond_to do |format|
        format.html do
          render inertia: { guide: guide_props, years: fiscal_year_choices, year_id: @year&.id.to_s, detail: params[:detail] == "1",
                            accounts: (Bookkeeping::AnnualAccountsProps.new(@accounts, view: helpers, detail: params[:detail] == "1").to_h if @accounts) }
        end
        format.csv do
          raise ActiveRecord::RecordNotFound if @accounts.nil?

          send_data Accounting::AccountantExport.statements_csv(@accounts), type: "text/csv; charset=utf-8",
                                                                             filename: "comptes-annuels-#{@year.label}#{'-approuves' if @accounts.approved?}-#{@year.legal_entity.name.parameterize}.csv"
        end
      end
    end

    private

    # Gardé dans l'adresse d'un exercice à l'autre, le choix ne vaut que là où
    # l'écran le propose.
    def ledger_reading? = params[:lecture] == "grand_livre" && @year.approved_statement.present?

    # L'exercice en cours de la fondation : celui qu'on regarde le plus.
    def default_year
      foundation = LegalEntity.actives.find_by(form: "foundation") || LegalEntity.actives.ordered.first
      foundation&.fiscal_year_for(Date.current) || foundation&.fiscal_years&.max_by(&:starts_on)
    end
  end
end
