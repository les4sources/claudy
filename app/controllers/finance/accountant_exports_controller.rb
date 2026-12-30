module Finance
  # Comptabilité › États › Export comptable (revue expert-comptable du
  # 2026-10-20) : un exercice d'une entité, en un ZIP de CSV pour le comptable.
  # Écran React (`app/frontend/pages/finance/accountant_exports/show.tsx`).
  class AccountantExportsController < ::InertiaController
    include AccountingReactScreen
    open_to_entity_readers :show, :download
    include FiscalYearChoices

    def show
      load_fiscal_years
      year = FiscalYear.find_by(id: params[:fiscal_year_id]) || @years.find { |candidate| candidate.covers?(Date.current) } || @years.first

      render inertia: { guide: guide_props, years: fiscal_year_choices, year_id: year&.id.to_s, download_url: finance_download_accountant_export_path }
    end

    def download
      year = FiscalYear.find(params.require(:fiscal_year_id))
      export = Accounting::AccountantExport.new(year)
      send_data export.zip, type: "application/zip", filename: export.filename
    end
  end
end
