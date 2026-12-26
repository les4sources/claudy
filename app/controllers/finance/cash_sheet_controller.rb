module Finance
  # Comptabilité > Caisse — la feuille du mois (epic #243, phase 2).
  #
  # C'est l'écran qui remplace la feuille papier : le mois, ses lignes, le solde
  # d'ouverture et le solde de clôture. La saisie se fait AU BAR, sur un
  # téléphone : le formulaire est en tête, la date se souvient d'une ligne à
  # l'autre, et un motif suffit à affecter la ligne.
  #
  # Le compte visé est la caisse ACTIVE, jamais un nom en dur : la production
  # tient sa caisse dans « Caisse du domaine », un seed en avait créé une
  # seconde, vide. Une feuille qui viserait un nom écrirait dans la mauvaise.
  # Écran React ; les données viennent de `Bookkeeping::CashSheetProps`.
  class CashSheetController < ::InertiaController
    include AccountingReactScreen

    before_action :get_account
    before_action :get_entry, only: %i[update exclude]

    def show
      sheet = Finance::CashSheet.new(cash_account: @account, month: parsed_month) if @account
      render inertia: { guide: guide_props, sheet: sheet && Bookkeeping::CashSheetProps.new(sheet: sheet, view: helpers).to_h,
                        default_date: params[:last_date].presence || Date.current.iso8601,
                        accounts_url: finance_general_accounts_path }
    end

    def create
      motif = CashMotif.find_by(id: params.dig(:cash_line, :cash_motif_id))
      Finance::RecordCashLine.new(
        cash_account: @account, motif: motif,
        entry_date: params.dig(:cash_line, :entry_date),
        label: params.dig(:cash_line, :label),
        amount_cents: euros_to_cents(params.dig(:cash_line, :amount)),
        notes: params.dig(:cash_line, :notes),
        whodunnit: current_user&.email
      ).run!

      back_to_sheet(notice: "Ligne enregistrée.", month: parsed_month(params.dig(:cash_line, :entry_date)))
    rescue Finance::RecordCashLine::MissingMotif, Finance::RecordCashLine::MonthClosed,
           ArgumentError, Date::Error, ActiveRecord::RecordInvalid => e
      refuse(e.message)
    end

    def update
      motif = CashMotif.find_by(id: params.dig(:cash_line, :cash_motif_id))
      Finance::UpdateCashLine.new(cash_entry: @entry, whodunnit: current_user&.email).update!(
        motif: motif || @entry.cash_motif,
        entry_date: params.dig(:cash_line, :entry_date),
        label: params.dig(:cash_line, :label),
        amount_cents: euros_to_cents(params.dig(:cash_line, :amount)),
        notes: params.dig(:cash_line, :notes)
      )

      back_to_sheet(notice: "Ligne corrigée.")
    rescue Finance::UpdateCashLine::MonthClosed, Accounting::UnpostCashEntry::ClosedFiscalYear,
           ArgumentError, Date::Error, ActiveRecord::RecordInvalid => e
      refuse(e.message)
    end

    # « Supprimer » n'existe pas : une ligne s'exclut avec un motif (règle B2).
    def exclude
      Finance::UpdateCashLine.new(cash_entry: @entry, whodunnit: current_user&.email)
                             .exclude!(params[:reason])

      back_to_sheet(notice: "Ligne retirée de la feuille, avec son motif.")
    rescue Finance::UpdateCashLine::MonthClosed, Accounting::UnpostCashEntry::ClosedFiscalYear,
           ArgumentError, ActiveRecord::RecordInvalid => e
      refuse(e.message)
    end

    # La photo de la feuille papier du mois (Michael, 2026-11-12). Pour
    # référence seulement : elle ne passe aucune écriture, et se joint donc
    # aussi à un mois arrêté. En joindre une autre remplace la précédente.
    def attach_photo
      month = parsed_month
      return back_to_sheet(month: month, alert: "Aucune caisse active.") unless @account
      return back_to_sheet(month: month, alert: "Choisis une photo ou un PDF de la feuille.") if params[:photo].blank?

      photo = CashSheetPhoto.find_or_initialize_by(cash_account: @account, month: month)
      replacing = photo.persisted?
      # Affecter (et non `attach`) : sur une fiche déjà enregistrée, `attach`
      # sauverait tout de suite, avant la validation du type de fichier.
      photo.file = params[:photo]
      photo.uploaded_by = current_user
      if photo.save
        back_to_sheet(month: month, notice: replacing ? "Photo de la feuille remplacée." : "Photo de la feuille jointe au mois.")
      else
        back_to_sheet(month: month, alert: photo.errors.full_messages.to_sentence)
      end
    end

    def remove_photo
      month = parsed_month
      CashSheetPhoto.for(@account, month)&.destroy! if @account
      back_to_sheet(month: month, notice: "Photo de la feuille retirée.")
    end

    private

    # Après un geste, la feuille se relit en entier : le solde courant de
    # CHAQUE ligne change dès qu'une ligne s'ajoute au milieu du mois. La date
    # tapée suit, pour la ligne d'après.
    def back_to_sheet(month: nil, notice: nil, alert: nil)
      redirect_to sheet_path(month || parsed_month), notice: notice, alert: alert
    end

    # Un refus se lit DANS le formulaire, qui garde ce qu'on a tapé.
    def refuse(message)
      redirect_to sheet_path(parsed_month), inertia: { errors: { base: message } }
    end

    def sheet_path(month)
      finance_cash_sheet_path(month: month.strftime("%Y-%m"), cash_account_id: @account&.id,
                              last_date: params.dig(:cash_line, :entry_date).presence)
    end

    # La caisse ACTIVE (note de Michael, 2026-09-08) : `kind: cash`, active, et
    # celle qu'on demande explicitement si la maison en tient plusieurs.
    def get_account
      scope = CashAccount.actives.where(kind: "cash").ordered
      @account = scope.find_by(id: params[:cash_account_id]) || scope.first
    end

    def get_entry
      @entry = CashEntry.where(cash_account_id: @account&.id).find(params[:id])
    end

    def parsed_month(raw = params[:month])
      raw.present? ? Date.parse(raw.length == 7 ? "#{raw}-01" : raw).beginning_of_month : Date.current.beginning_of_month
    rescue Date::Error
      Date.current.beginning_of_month
    end

    # Montant saisi en euros, virgule tolérée, signe ignoré : c'est le motif qui
    # décide du sens.
    def euros_to_cents(raw)
      (raw.to_s.tr(",", ".").to_f * 100).round.abs
    end
  end
end
