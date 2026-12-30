module Accounting
  # Borne TOUTE lecture comptable aux structures d'une forme donnée, le temps
  # d'un bloc (rôle « Compta SSI », Michael 2026-12-30). Le contrôle d'accès
  # l'ouvre autour de l'action entière (`AccessControl#within_reader_entity`) :
  # un écran qui oublierait de filtrer ne montre donc rien d'une autre structure,
  # et l'identifiant d'une pièce étrangère tapé dans l'adresse répond 404.
  #
  # Ce que le bloc NE borne PAS : une association suivie depuis une pièce déjà
  # chargée (`entry.source`), le SQL écrit à la main, et un modèle absent d'ici.
  # Voilà pourquoi les écrans se déclarent un par un (`open_to_entity_readers`).
  class EntityScope
    # Les modèles qui portent eux-mêmes leur structure. Une spec vérifie qu'aucune
    # table à `legal_entity_id` n'y manque.
    OWNED = %w[
      AllocationRule AllocationSuggestion BudgetLine CashAccount CashAllocation CashMotif ComplianceObligation
      ConsignmentReport ExpenseReport FiscalYear FixedAsset JournalEntry Lettering Liability ManualEntry
      PurchaseInvoice RecurringExpense SalesInvoice StripeCategoryMapping VatReturn
    ].freeze

    def initialize(forms:)
      @forms = forms
    end

    def within(&block)
      relations.reduce(block) { |inner, relation| -> { relation.scoping(all_queries: true, &inner) } }.call
    end

    private

    # Écrit en SQL, exprès : `scoping(all_queries: true)` se FUSIONNE dans le
    # chargement d'une association, et une condition d'ActiveRecord sur `id`
    # remplacerait la sienne (`facture.third_party` rendait le premier tiers
    # venu, `ecriture.journal_lines` les lignes de toutes les écritures). Du SQL
    # brut s'ajoute toujours, et un `rewhere` ne l'enlève pas non plus.
    def only(model, column, *subqueries)
      name = "#{model.quoted_table_name}.#{model.connection.quote_column_name(column)}"
      model.where(subqueries.map { |subquery| "#{name} IN (#{subquery})" }.join(" OR "))
    end

    def relations
      OWNED.map { |name| only(name.constantize, :legal_entity_id, entities) } +
        [CashEntry, CodaStatement].map { |model| only(model, :cash_account_id, cash_accounts.select(:id).to_sql) } +
        [only(LegalEntity, :id, entities), approved_statements, only(JournalLine, :journal_entry_id, entries.select(:id).to_sql), accounts, third_parties, teams]
    end

    # Les identifiants des structures lues, en SQL ; « NULL » n'en ouvre aucune.
    def entities = @entities ||= LegalEntity.where(form: @forms).pluck(:id).join(", ").presence || "NULL"

    def entries = only(JournalEntry, :legal_entity_id, entities)
    def cash_accounts = only(CashAccount, :legal_entity_id, entities)
    def approved_statements = only(ApprovedStatement, :fiscal_year_id, only(FiscalYear, :legal_entity_id, entities).select(:id).to_sql)
    def approved_balances = ApprovedBalance.where(approved_statement_id: approved_statements.select(:id))
    def invoices = only(PurchaseInvoice, :legal_entity_id, entities)
    def lines = JournalLine.where(journal_entry_id: entries.select(:id))
    def invoice_lines = PurchaseInvoiceLine.where(purchase_invoice_id: invoices.select(:id))

    # Le plan comptable, les tiers et les pôles sont communs aux structures :
    # seuls ceux qui servent à celle-ci se lisent. Le nom d'un compte de prêt ou
    # d'un fournisseur dit déjà quelque chose des autres. Un compte retiré du
    # plan reste lisible sur les écritures qui le portent.
    def accounts
      GeneralAccount.with_deleted { only(GeneralAccount, :id, *[lines, invoice_lines, cash_accounts, approved_balances].map { |owned| owned.select(:general_account_id).to_sql }) }
    end

    def third_parties = only(ThirdParty, :id, *[lines, invoices].map { |owned| owned.select(:third_party_id).to_sql })
    def teams = only(Team, :id, *[lines, invoice_lines].map { |owned| owned.select(:team_id).to_sql })
  end
end
