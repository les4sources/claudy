module Finance
  # Comptabilité › Clôture › Comptes annuels › « Préparer le PV » (Michael,
  # 2026-12-30) : on dit quand, où et avec qui les comptes s'approuvent, Claudy
  # écrit le procès-verbal dans Documents. Écran React
  # (`app/frontend/pages/finance/annual_minutes/new.tsx`).
  class AnnualMinutesController < ::InertiaController
    include AccountingReactScreen

    before_action :load_fiscal_year

    def new
      render inertia: { guide: guide_props, **Bookkeeping::AnnualMinutesProps.new(@year, view: helpers).to_h }
    end

    def create
      meeting = Accounting::AnnualMinutes::Meeting.new(**meeting_params, fiscal_year: @year)
      if meeting.valid?
        file = Accounting::AnnualMinutes::Prepare.new(meeting: meeting, user: current_user).call
        redirect_to documents_file_path(file), notice: "Le PV est prêt. Complète les passages « à compléter » après la réunion."
      else
        redirect_to new_finance_annual_minute_path(fiscal_year_id: @year.id), inertia: { errors: form_errors(meeting) }
      end
    end

    private

    def load_fiscal_year = @year = FiscalYear.find(params[:fiscal_year_id])

    def meeting_params
      params.require(:meeting).permit(:held_on, :convened_on, *Accounting::AnnualMinutes::Meeting::SHORT_TEXTS,
                                      people: %i[name attendance represented_by shares]).to_h.symbolize_keys
    end
  end
end
