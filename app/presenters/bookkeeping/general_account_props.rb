module Bookkeeping
  # Le plan comptable, et la fiche d'un compte.
  class GeneralAccountProps < BaseProps
    FILTER_LABELS = { nil => "Tous", "used" => "Utilisés en %{year}", "unused" => "Sans écriture en %{year}", "inactive" => "Inactifs" }.freeze

    # `accounts` : ceux de la classe choisie. Les filtres vivent dans l'adresse,
    # chaque pastille garde les autres.
    def index(accounts, usage:, klass:, filter:, sort:, descending:)
      @query = { klass: klass, annee: usage.year, usage: filter, tri: (sort unless sort == "code" && !descending), sens: ("desc" if descending) }
      {
        year: usage.year,
        years: Accounting::ChartUsage.years.map { |year| segment(year.to_s, year == usage.year, annee: year) },
        classes: [segment("Toutes les classes", klass.nil?, klass: nil)] + (1..7).map { |n| segment("Classe #{n}", klass == n, klass: n) },
        filters: FILTER_LABELS.map do |value, label|
          segment(format(label, year: usage.year), value == filter, usage: value).merge(count: usage.select(accounts, value).size)
        end,
        class_empty: accounts.empty?,
        accounts: usage.sort(usage.select(accounts, filter), sort, descending: descending).map { |account| account_props(account, usage) },
        sort: { key: sort, direction: descending ? "desc" : "asc",
                urls: Accounting::ChartUsage::SORTS.map { |key| { key: key, asc: list_url(tri: key, sens: nil), desc: list_url(tri: key, sens: "desc") } } },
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

    private

    def list_url(**changes) = view.finance_general_accounts_path(@query.merge(changes).compact)
    def segment(label, current, **changes) = { label: label, href: list_url(**changes), current: current }

    def account_props(account, usage)
      last_on = usage.last_on(account)
      { id: account.id, code: account.code, name: account.name, nature_label: account.nature_label, reconcilable: account.reconcilable?,
        long_term: account.long_term?, active: account.active?, edit_url: view.edit_finance_general_account_path(account),
        activation_url: view.activation_finance_general_account_path(account),
        entries_count: usage.entries_count(account), ledger_url: ledger_url(account, usage.year),
        last_label: long_date(last_on), last_ledger_url: (ledger_url(account, last_on.year) if last_on),
        still_used_by: usage.still_used_by(account) }
    end

    def ledger_url(account, year)
      view.finance_ledger_path(general_account_id: account.id, from: Date.new(year).iso8601, to: Date.new(year).end_of_year.iso8601)
    end
  end
end
