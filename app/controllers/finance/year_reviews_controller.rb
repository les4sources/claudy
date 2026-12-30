module Finance
  # Comptabilité › Livres › Revue de l'année (Michael, 2026-12-30, demande de
  # Gaëlle) : relire tout un exercice compte par compte, corriger un compte sur
  # place, dire « tout est bon ». Les règles vivent dans `Accounting::YearReview`
  # et `Accounting::ChangeLineAccount`.
  # Écran React (`app/frontend/pages/finance/year_reviews/show.tsx`).
  class YearReviewsController < ::InertiaController
    include AccountingReactScreen
    include Finance::LedgerReading

    before_action :set_year
    before_action :set_account, only: %i[lines approve reopen]

    def show
      review = Bookkeeping::YearReviewProps.new(@review, view: helpers, params: params) if @review

      render inertia: {
        guide: -> { guide_props },
        entities: entity_segments(all: false, drop: %i[fiscal_year_id]),
        years: year_segments,
        targets: -> { select_options(Accounting::ChangeLineAccount.target_accounts) },
        review: -> { review&.to_h },
        **on_demand_props
      }
    end

    # Les lignes d'un compte, demandées quand il s'ouvre.
    def lines
      lines = Bookkeeping::YearReviewProps.new(@review, view: helpers, params: params).account(@account) { |entry| entry_url(entry) }
      render json: InertiaRails.configuration.prop_transformer(props: lines)
    end

    def approve
      @review.approve!(@account, line_ids: Array(params[:line_ids]).map(&:to_i), user: current_user)
      redirect_back_or_to finance_year_review_path(fiscal_year_id: @year.id), notice: "#{@account} : tout est bon."
    end

    def reopen
      @review.reopen!(@account)
      redirect_back_or_to finance_year_review_path(fiscal_year_id: @year.id), notice: "#{@account} est à relire."
    end

    private

    # Un exercice appartient à une structure : il suffit à dire les deux. Sans
    # lui, le plus ancien exercice encore ouvert : en janvier, c'est l'année
    # qu'on clôture qui se relit, pas celle qui commence.
    def set_year
      @entities = LegalEntity.actives.ordered.to_a
      @year = FiscalYear.find_by(id: params[:fiscal_year_id])
      @entity = @year&.legal_entity || @entities.find { |e| e.id == params[:legal_entity_id].to_i } ||
                @entities.find { |e| e.form == "foundation" } || @entities.first
      @years = @entity ? FiscalYear.where(legal_entity_id: @entity.id).order(:starts_on).to_a : []
      @year ||= @years.find { |year| !year.closed? } || @years.last
      @review = Accounting::YearReview.new(@year, query: params[:q]) if @year
    end

    def set_account
      raise ActiveRecord::RecordNotFound if @review.nil?

      @account = GeneralAccount.with_deleted { GeneralAccount.find(params[:account_id]) }
    end

    def year_segments
      kept = request.query_parameters.slice("q", "famille", "etat")
      @years.map { |year| { label: year.label, href: finance_year_review_path(kept.merge(fiscal_year_id: year.id)), current: year == @year } }
    end
  end
end
