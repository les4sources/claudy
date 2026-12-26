module Finance
  # Comptabilité > Caisse > Comptages (epic #243, phase 3).
  #
  # Vingt secondes, une grille de dénominations, et la caisse dit si elle est
  # juste. L'écran n'existe que pour rendre le geste assez court pour être fait
  # chaque semaine : c'est l'absence de comptage régulier, pas la malhonnêteté,
  # qui a produit −628 € d'écart introuvable.
  # Écrans React ; les données viennent de `Bookkeeping::CashCountProps`.
  class CashCountsController < ::InertiaController
    include AccountingReactScreen

    before_action :get_account
    before_action :get_count, only: %i[edit update]

    def index
      render inertia: page_props.index.merge(guide: guide_props)
    end

    def new
      render_form(CashCount.new(cash_account: @account), day: asked_day || Date.current)
    end

    def edit
      render_form(@count, day: asked_day || @count.counted_on)
    end

    def create
      after_record(record!)
    rescue ActiveRecord::RecordInvalid, Finance::RecordCashCount::MissingResolution,
           Finance::RecordCashCount::MissingAccount,
           Finance::RecordCashCount::MissingDifferenceAccount,
           Finance::RecordCashLine::MonthClosed, Date::Error => e
      refuse(e, new_finance_cash_count_path(form_params))
    end

    def update
      after_record(record!(@count))
    rescue ActiveRecord::RecordInvalid, Finance::RecordCashCount::MissingResolution,
           Finance::RecordCashCount::AlreadyValidated,
           Finance::RecordCashCount::MissingDifferenceAccount,
           Finance::RecordCashLine::MonthClosed, Date::Error => e
      refuse(e, edit_finance_cash_count_path(@count, form_params))
    end

    private

    def page_props = Bookkeeping::CashCountProps.new(view: helpers)

    def render_form(count, day:)
      render inertia: page_props.form(count, account: @account, counted_on: day, expected_cents: expected_for(day))
                                .merge(guide: guide_props)
    end

    # Un refus ramène au formulaire, qui garde les quantités tapées et relit le
    # solde théorique de la date comptée.
    def refuse(error, form_path)
      errors = error.respond_to?(:record) ? form_errors(error.record) : { base: error.message }
      redirect_to form_path, inertia: { errors: errors }
    end

    # La date du champ suit dans l'adresse : l'écart se lit sur SON solde.
    def form_params = { counted_on: params.dig(:cash_count, :counted_on), cash_account_id: params[:cash_account_id] }.compact_blank

    def asked_day
      Date.iso8601(params[:counted_on]) if params[:counted_on].present?
    rescue Date::Error
      nil
    end

    def record!(existing = nil)
      Finance::RecordCashCount.new(
        cash_account: @account, counted_on: counted_on,
        denominations: params.dig(:cash_count, :denominations)&.to_unsafe_h,
        comment: params.dig(:cash_count, :comment),
        resolution: params.dig(:cash_count, :resolution),
        counted_by: current_user, count: existing, whodunnit: current_user&.email
      ).run!
    end

    # Un brouillon renvoie à la feuille du mois compté : on y va pour saisir la
    # ligne qui manque, c'est le geste suivant et il ne doit pas se chercher.
    def after_record(count)
      if count.draft?
        redirect_to finance_cash_sheet_path(month: count.counted_on.strftime("%Y-%m"),
                                            cash_account_id: @account&.id),
                    notice: "Comptage gardé en brouillon — #{signed(count.difference_cents)} à retrouver. " \
                            "Saisis la ligne manquante, puis reprends le comptage."
      elsif count.balanced?
        redirect_to finance_cash_counts_path, notice: "Caisse juste au centime. C'est noté."
      else
        redirect_to finance_cash_counts_path,
                    notice: "Écart de #{signed(count.difference_cents)} assumé et écrit " \
                            "sur le compte des écarts de caisse."
      end
    end

    def signed(cents)
      "#{cents.negative? ? '−' : '+'}#{helpers.number_to_currency(cents.abs / 100.0)}"
    end

    def counted_on
      raw = params.dig(:cash_count, :counted_on)
      raw.present? ? Date.parse(raw) : Date.current
    end

    def expected_for(date)
      return 0 if @account.blank?

      Finance::CashSheet.accounting_balance(cash_account: @account, up_to: date)
    end

    # La caisse ACTIVE, comme la feuille : jamais un nom en dur.
    def get_account
      scope = CashAccount.actives.where(kind: "cash").ordered
      @account = scope.find_by(id: params[:cash_account_id]) || scope.first
    end

    def get_count
      @count = CashCount.find(params[:id])
      return unless @count.validated?

      redirect_to finance_cash_counts_path, alert: "Un comptage validé ne se modifie plus — refais-en un."
    end
  end
end
