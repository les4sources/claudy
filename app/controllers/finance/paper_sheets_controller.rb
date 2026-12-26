module Finance
  # Fiches papier et écran d'encodage matriciel (issue #158).
  # Écrans React ; les données viennent de `PaperSheets::PageProps`.
  class PaperSheetsController < ::InertiaController
    include AccountsReactScreen

    before_action :get_sheet, only: [:show, :edit, :update, :destroy, :encode, :save_encoding]

    def index
      render inertia: page_props.index(PaperSheet.recent_first.includes(:account_entries))
    end

    def show
      redirect_to encode_finance_paper_sheet_path(@sheet)
    end

    def new
      render inertia: page_props.form(PaperSheet.new(period_month: Date.current.beginning_of_month, channel: "bar"))
    end

    def create
      @sheet = PaperSheet.new(sheet_params)

      if @sheet.save
        redirect_to encode_finance_paper_sheet_path(@sheet), notice: "Fiche créée — à toi de l'encoder."
      else
        redirect_to new_finance_paper_sheet_path, inertia: { errors: form_errors(@sheet) }
      end
    end

    def edit
      render inertia: page_props.form(@sheet)
    end

    def update
      if @sheet.update(sheet_params)
        redirect_to encode_finance_paper_sheet_path(@sheet), notice: "Fiche mise à jour."
      else
        redirect_to edit_finance_paper_sheet_path(@sheet), inertia: { errors: form_errors(@sheet) }
      end
    end

    def destroy
      @sheet.soft_delete!(validate: false)
      redirect_to finance_paper_sheets_path, notice: "Fiche supprimée."
    end

    # La matrice : une ligne par article du canal, une colonne par compte actif.
    def encode
      entries = AccountEntry.unscoped.where(paper_sheet_id: @sheet.id)
                            .index_by { |entry| [entry.member_account_id, entry.catalog_item_id] }

      render inertia: page_props.encode(@sheet, items: @sheet.catalog_items.to_a,
                                                accounts: MemberAccount.ordered.where(active: true).to_a, entries: entries)
    end

    def save_encoding
      report = Finance::EncodePaperSheet.new(
        sheet: @sheet,
        cells: params[:cells]&.to_unsafe_h,
        entry_mode: params[:entry_mode],
        whodunnit: current_user&.email
      ).run!

      redirect_to encode_finance_paper_sheet_path(@sheet), notice: "Fiche enregistrée : #{report.summary}."
    end

    private

    def page_props = PaperSheets::PageProps.new(view: helpers)

    def get_sheet
      @sheet = PaperSheet.find(params[:id])
    end

    def sheet_params
      params.require(:paper_sheet).permit(:period_month, :channel, :status, :entry_mode,
                                          :member_account_id, :notes, :photo)
    end
  end
end
