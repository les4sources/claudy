module Finance
  # Le grand livre général : toutes les lignes d'un compte, dans l'ordre, avec le
  # solde qui court. C'est la lecture qui permet de répondre « d'où vient ce
  # chiffre » sans rouvrir un tableur.
  class LedgerController < Finance::AccountingBaseController
    include Finance::BooksPeriod

    breadcrumb "Grand livre", :finance_ledger_path, match: :exact

    def index
      load_books_period
      load_account_filters
      @accounts = GeneralAccount.ordered
      @third_parties = ThirdParty.ordered

      @lines = []
      return if @account.blank?

      # Le solde d'ouverture est celui d'AVANT la période lue, sinon la première
      # ligne affichée semblerait sortir de nulle part. Il suit la convention
      # de `Accounting::Balances` : l'à-nouveau de l'exercice quand il existe,
      # et des charges et produits qui repartent de zéro chaque année.
      section = Accounting::GeneralLedger.new(
        entities: @entity || @entities.to_a, from: @from, to: @to, account: @account, third_party_id: third_party_filter
      ).section(@account)
      @opening_cents = section.opening_cents
      @lines = section.running
      @closing_cents = section.closing_cents
    end

    # Tout le grand livre de la structure ; avec un compte, ce que l'écran montre.
    def export
      load_books_period
      load_account_filters
      return redirect_unexportable(finance_ledger_path(books_params)) unless books_exportable?

      workbook = Accounting::BooksWorkbook.new(entity: @entity, from: @from, to: @to)
      content = @account ? workbook.ledger(account: @account, third_party_id: third_party_filter) : workbook.ledger
      send_workbook content, workbook.filename("grand-livre", account: @account)
    end

    private

    def load_account_filters
      @account = GeneralAccount.find_by(id: params[:general_account_id])
      # Le filtre par tiers (2026-10-30), ouvert depuis la balance tiers.
      # « none » = les lignes posées sans tiers.
      @without_third_party = params[:third_party_id] == "none"
      @third_party = ThirdParty.find_by(id: params[:third_party_id]) unless @without_third_party
    end

    def third_party_filter
      return nil if @without_third_party

      @third_party&.id || Accounting::GeneralLedger::ANY
    end
  end
end
