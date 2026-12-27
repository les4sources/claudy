module Finance
  # Comptabilité > Notes de frais (epic #241, phase 1).
  #
  # Une feuille à plusieurs lignes qu'on remplit d'une traite, les photos des
  # tickets déposées au passage (ou la mention « fourni sur papier »), puis le
  # passage en traitement.
  #
  # Qui saisit ne choisit PAS le compte de charge (Michael, 2026-10-18) : un
  # membre du collectif sait ce qu'il a acheté et pour quel pôle, pas où ça va
  # dans le plan comptable. La compta l'attribue au traitement, ligne par
  # ligne, depuis la fiche de la note (`start_processing`).
  #
  # L'action de passage en traitement ne s'appelle pas `process` : c'est déjà le
  # point d'entrée de toute action Rails (`AbstractController#process`), et
  # l'écraser casserait le contrôleur entier.
  #
  # Écrans React ; la compta lit `Bookkeeping::ExpenseReportProps`, et partage
  # avec « Mes notes de frais » le formulaire et les lignes.
  class ExpenseReportsController < ::InertiaController
    include AccountingReactScreen
    include ExpenseReportFormScreen

    # Rentrer une note est l'affaire de chaque membre (Michael, 2026-11-12) :
    # la Comptabilité est aux Administratifs, mais la saisie reste ouverte à
    # qui écrit dans les Comptes (Sourciers compris). Le traitement, lui, reste
    # en Comptabilité.
    access_section :accounts, only: %i[new create]
    # La fiche s'ouvre aussi à son bénéficiaire (Michael, 2026-12-09) : les
    # notifications (« payée », « information demandée », commentaire) pointent
    # ici ; sans la Comptabilité, il est renvoyé vers « Mes notes de frais ».
    access_section %i[accounting everyone], only: :show

    before_action :get_report, only: %i[show edit update destroy start_processing reject pay_in_cash unprocess]

    def index
      load_entity_filter
      reports = filtered_scope.includes(:human, :legal_entity, :expense_lines).recent_first.to_a
      render inertia: props.index(reports, params).merge(entities: entity_segments, guide: guide_props)
    end

    def show
      return redirect_to_member_note unless current_user.can_read?(:accounting)

      render inertia: props.sheet(@report).merge(
        thread: Comments::ThreadProps.new(commentable: @report, current_user: current_user, view: helpers).to_h,
        guide: guide_props
      )
    end

    def new
      report = ExpenseReport.new(
        kind: params[:kind].presence_in(ExpenseReport::KINDS) || "expenses",
        # Venue du tableau de bord d'un membre : le bénéficiaire est déjà connu.
        human: Human.find_by(id: params[:human_id].presence),
        legal_entity: default_entity,
        submitted_on: Date.current
      )
      render inertia: form_props(report)
    end

    def create
      @report = ExpenseReport.new(report_params)
      @report.created_by = current_user

      if @report.save
        notice = "Note enregistrée — #{@report.expense_lines.size} ligne(s), #{helpers.expense_amount(@report.total_cents)}."
        # Sans la Comptabilité, la fiche de la compta est fermée : sa note
        # s'ouvre dans « Mes notes de frais », celle d'un autre ramène au
        # tableau de bord du membre, d'où vient le bouton.
        if current_user.can_read?(:accounting)
          redirect_to finance_expense_report_path(@report), notice: notice
        elsif @report.human_id == current_user.human_id
          # Sa propre note : la fiche dit quel numéro écrire sur chaque ticket papier.
          redirect_to my_expense_report_path(@report), notice: notice
        else
          redirect_out dashboard_path(human_id: @report.human_id), notice: notice
        end
      else
        redirect_to new_finance_expense_report_path(kind: @report.kind, human_id: @report.human_id), inertia: report_errors(@report)
      end
    end

    def edit
      return refuse_edit unless @report.editable?

      render inertia: form_props(@report)
    end

    def update
      return refuse_edit unless @report.editable?

      if @report.update(report_params)
        redirect_to finance_expense_report_path(@report), notice: "Note mise à jour."
      else
        redirect_to edit_finance_expense_report_path(@report), inertia: report_errors(@report)
      end
    end

    # Une note enregistrée ou rejetée se supprime — rien ne la référence encore.
    # Passée en traitement, elle porte une pièce comptable : elle se contre-passe.
    def destroy
      if @report.editable? || @report.rejected?
        @report.soft_delete!
        redirect_to finance_expense_reports_path, notice: "Note supprimée."
      else
        redirect_to finance_expense_report_path(@report),
                    alert: "Une note en traitement ne se supprime pas — contre-passe son écriture."
      end
    end

    # Les comptes et les pôles choisis ligne par ligne arrivent avec la date
    # (`accounts[id]`, `teams[id]`) : attribuer et traiter, c'est le même geste.
    def start_processing
      ExpenseReports::Process.new(expense_report: @report, processed_on: params[:processed_on],
                                  accounts: chosen_for(:accounts), teams: chosen_for(:teams),
                                  whodunnit: current_user&.email).run!
      redirect_to finance_expense_report_path(@report),
                  notice: "Note #{@report.reload.reference} passée en traitement — l'écriture est au grand livre."
    rescue ExpenseReports::Process::BadStatus, ExpenseReports::Process::NoLines,
           ExpenseReports::Process::MissingFiscalYear, ExpenseReports::Process::MissingAccount,
           ExpenseReports::Process::UnknownTeam,
           Accounting::PostExpenseReport::MissingAccount,
           Accounting::PostExpenseReport::NoLines,
           Accounting::PostDocument::MissingFiscalYear, Date::Error => e
      redirect_to finance_expense_report_path(@report), alert: e.message
    end

    def reject
      ExpenseReports::Reject.new(expense_report: @report, reason: params[:rejection_reason],
                                 whodunnit: current_user&.email).run!
      redirect_to finance_expense_report_path(@report), notice: "Note rejetée, avec son motif."
    rescue ExpenseReports::Reject::BadStatus, ExpenseReports::Reject::MissingReason,
           ActiveRecord::RecordInvalid => e
      redirect_to finance_expense_report_path(@report), alert: e.message
    end

    def pay_in_cash
      ExpenseReports::PayInCash.new(expense_report: @report, paid_on: params[:paid_on],
                                    whodunnit: current_user&.email).run!
      redirect_to finance_expense_report_path(@report),
                  notice: "Note payée en espèces — la sortie de caisse est enregistrée."
    rescue ExpenseReports::PayInCash::BadStatus, ExpenseReports::PayInCash::NoCashAccount,
           ExpenseReports::PayInCash::MonthClosed,
           Accounting::PostExpenseReport::MissingAccount,
           Accounting::PostCashEntry::NotFullyAllocated,
           Accounting::PostDocument::MissingFiscalYear,
           ActiveRecord::RecordInvalid, Date::Error => e
      redirect_to finance_expense_report_path(@report), alert: e.message
    end

    def unprocess
      ExpenseReports::Unprocess.new(expense_report: @report, whodunnit: current_user&.email).run!
      redirect_to finance_expense_report_path(@report),
                  notice: "Écriture contre-passée — la note est de nouveau modifiable, elle garde son numéro."
    rescue ExpenseReports::Unprocess::NotProcessing, ExpenseReports::Unprocess::AlreadyPaid,
           ExpenseReports::Unprocess::ClosedFiscalYear,
           Accounting::ReverseEntry::AlreadyReversed,
           Accounting::PostDocument::MissingFiscalYear => e
      redirect_to finance_expense_report_path(@report), alert: e.message
    end

    private

    def get_report = @report = ExpenseReport.includes(:expense_lines).find(params[:id])

    # Hors Comptabilité, seul le bénéficiaire passe, vers sa propre fiche ; aux
    # autres, la même porte fermée qu'avant.
    def redirect_to_member_note
      if current_user.human_id.present? && @report.human_id == current_user.human_id
        redirect_to my_expense_report_path(@report)
      else
        deny_access!(AccessControl::NO_ACCESS)
      end
    end

    def chosen_for(key)
      return {} if params[key].blank?

      params.require(key).permit(@report.expense_lines.map { |line| line.id.to_s }).to_h
    end

    def refuse_edit
      redirect_to finance_expense_report_path(@report),
                  alert: "Cette note n'est plus modifiable — sa pièce comptable existe."
    end

    def filtered_scope
      scope = ExpenseReport.all
      scope = scope.with_status(params[:status]) if params[:status].presence_in(ExpenseReport::STATUSES)
      scope = scope.of_kind(params[:kind]) if params[:kind].presence_in(ExpenseReport::KINDS)
      scope = scope.for_human(params[:human_id]) if params[:human_id].present?
      scope = scope.where(legal_entity_id: params[:legal_entity_id]) if params[:legal_entity_id].present?
      scope = scope.where(submitted_on: ..parsed_date(params[:to])) if parsed_date(params[:to])
      scope = scope.where(submitted_on: parsed_date(params[:from])..) if parsed_date(params[:from])
      scope
    end

    # Hors Comptabilité, la saisie s'affiche dans l'espace du membre.
    def set_accounting_shell
      return super if current_user.nil? || current_user.can_read?(:accounting)

      @projects_view = true
    end

    def props = Bookkeeping::ExpenseReportProps.new(view: helpers)

    def form_props(report)
      accountant = current_user.can_read?(:accounting)
      cancel_url = if report.persisted? then finance_expense_report_path(report)
                   elsif accountant then finance_expense_reports_path
                   else dashboard_path
                   end
      { report: props.form(report), member_space: !accountant, humans: select_options(Human.ordered_all, label: :name), cancel_url: cancel_url,
        url: report.persisted? ? finance_expense_report_path(report) : finance_expense_reports_path,
        guide: (guide_props if accountant), **report_form_choices }
    end

    def default_entity
      LegalEntity.find_by(name: "Fondation Les 4 Sources") || LegalEntity.actives.ordered.first
    end

    def parsed_date(raw)
      raw.present? ? Date.parse(raw) : nil
    rescue Date::Error
      nil
    end

    def report_params
      params.require(:expense_report).permit(
        :kind, :human_id, :legal_entity_id, :submitted_on, :notes,
        # Pas de `general_account_id` : le compte s'attribue au traitement, pas
        # à la saisie — même en forgeant la requête.
        expense_lines_attributes: %i[id spent_on label supplier_name doc_kind amount_in_euros
                                     team_id analytic_account_id distance_km distance_in_km
                                     position receipt receipt_on_paper _destroy]
      )
    end
  end
end
