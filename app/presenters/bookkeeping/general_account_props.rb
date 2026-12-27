module Bookkeeping
  # Le plan comptable, et la fiche d'un compte.
  class GeneralAccountProps < BaseProps
    def index(accounts, klass:)
      {
        klass: klass,
        classes: [{ label: "Toutes les classes", href: view.finance_general_accounts_path, current: klass.nil? }] +
          (1..7).map { |n| { label: "Classe #{n}", href: view.finance_general_accounts_path(klass: n), current: klass == n } },
        accounts: accounts.map do |account|
          { id: account.id, code: account.code, name: account.name, nature_label: account.nature_label, reconcilable: account.reconcilable?,
            long_term: account.long_term?, active: account.active?, edit_url: view.edit_finance_general_account_path(account) }
        end,
        urls: { new: view.new_finance_general_account_path(klass: klass) }
      }
    end

    def form(account)
      {
        account: %i[code name klass nature].index_with { |name| field(account.public_send(name)) }
                                           .merge(reconcilable: account.reconcilable?, long_term: account.long_term?, active: account.active?),
        title: account.code_was,
        natures: choices(GeneralAccount::NATURE_LABELS),
        nature_by_class: GeneralAccount::NATURE_BY_KLASS.map { |klass, nature| { klass: klass.to_s, nature: nature } },
        urls: { index: view.finance_general_accounts_path, account: (view.finance_general_account_path(account) if account.persisted?) }
      }
    end
  end
end
