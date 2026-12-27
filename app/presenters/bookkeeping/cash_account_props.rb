module Bookkeeping
  # Les comptes de trésorerie, et la saisie de l'IBAN d'un compte en banque.
  class CashAccountProps < BaseProps
    def list(accounts)
      accounts.map do |account|
        { id: account.id, name: account.name, active: account.active?, entity_name: account.legal_entity&.name, kind_label: account.kind_label,
          general_account: account.general_account.to_s, iban: account.iban.presence,
          edit_url: (view.edit_finance_cash_account_path(account) if account.bank?) }
      end
    end

    def form(account)
      { iban: field(account.iban), name: account.name, kind_label: account.kind_label, entity_name: account.legal_entity&.name,
        general_account: account.general_account.to_s,
        urls: { index: view.finance_cash_accounts_path, update: view.finance_cash_account_path(account) } }
    end
  end
end
