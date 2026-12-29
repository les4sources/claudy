module Bookkeeping
  # Où en est chaque compte Stripe (`Finance::StripeAccounts#blocks`), et où va
  # chaque catégorie de ventes.
  class StripeProps < BaseProps
    def index(blocks)
      {
        accounts: blocks.map { |block| account_props(block) },
        modes: choices(CashAccount::STRIPE_MODE_LABELS),
        urls: { queue: view.finance_unallocated_cash_entries_path, cost: view.finance_collection_cost_path }
      }
    end

    # Une catégorie vide vaut « sans catégorie » : une catégorie comme une autre.
    def form(mapping)
      {
        mapping: %i[account_key category general_account_id team_id legal_entity_id].index_with { |name| field(mapping.public_send(name)) },
        title: (mapping.category_label if mapping.persisted?),
        accounts: records_with(mapping.general_account, GeneralAccount.actives.ordered, :to_s),
        teams: records(Team.ordered),
        entities: records_with(mapping.legal_entity, LegalEntity.actives.ordered),
        urls: { index: view.finance_stripe_path, create: view.finance_stripe_category_mappings_path,
                update: (view.finance_stripe_category_mapping_path(mapping) if mapping.persisted?) }
      }
    end

    private

    def account_props(block)
      account = block[:account]
      {
        id: account.id, name: account.name, mode: account.stripe_mode, mode_label: account.stripe_mode_label,
        account_key: account.stripe_account_key.presence, entity_name: account.legal_entity&.name, ledger: account.ledger?,
        payouts_count: block[:payouts_count], transactions_count: block[:transactions_count], pending_count: block[:pending_count],
        last_import_on: long_date(block[:last_import_at]&.to_date),
        mappings: block[:mappings].map { |mapping| mapping_row(mapping) },
        uncovered: block[:uncovered].map do |row|
          { label: row[:label], count: row[:count], gross_cents: row[:gross_cents],
            detail: detail("stripe", compte: account.stripe_account_key, categorie: row[:category].presence || "aucune", mesure: "brut"),
            new_url: view.new_finance_stripe_category_mapping_path(account_key: account.stripe_account_key, category: row[:category]) }
        end,
        urls: { mode: view.finance_stripe_account_mode_path(account), pending: view.finance_unallocated_cash_entries_path(cash_account_id: account.id),
                new_mapping: view.new_finance_stripe_category_mapping_path(account_key: account.stripe_account_key) }
      }
    end

    def mapping_row(mapping)
      { id: mapping.id, category: mapping.category_label, general_account: mapping.general_account.to_s, team_name: mapping.team&.name,
        entity_name: mapping.legal_entity&.name, urls: { edit: view.edit_finance_stripe_category_mapping_path(mapping),
                                                         remove: view.finance_stripe_category_mapping_path(mapping) } }
    end
  end
end
