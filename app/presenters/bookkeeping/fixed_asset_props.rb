module Bookkeeping
  # Le registre des immobilisations d'une structure, et les dotations d'un de
  # ses exercices.
  class FixedAssetProps < BaseProps
    def index(entity:, years:, year:, assets:, posting:, ledger_check:)
      {
        entity_name: entity&.name,
        years: years.map { |choice| { value: choice.id.to_s, label: choice.label } },
        year: (year_props(year, posting) if year),
        assets: assets.map { |asset| row(asset, year) },
        totals: { acquisition_cents: assets.sum(&:acquisition_cents), depreciated_cents: assets.sum(&:depreciated_cents), net_cents: assets.sum(&:net_book_value_cents) },
        ledger_check: ledger_check.map do |check|
          { code: check[:account].code, name: check[:account].name, registry_cents: check[:registry_cents], ledger_cents: check[:ledger_cents] }
        end,
        urls: { new: view.new_finance_fixed_asset_path(legal_entity_id: entity&.id), depreciate: view.depreciate_finance_fixed_assets_path }
      }
    end

    def form(asset)
      class_two = records(GeneralAccount.actives.in_class(2).ordered, :to_s)
      {
        asset: %i[name legal_entity_id team_id general_account_id depreciation_account_id expense_account_id acquired_on useful_life_years disposed_on notes]
          .index_with { |name| field(asset.public_send(name)) }
          .merge(acquisition_cents: asset.acquisition_cents, prior_depreciation_cents: asset.prior_depreciation_cents.to_i.nonzero?),
        title: asset.name_was,
        entities: records(LegalEntity.actives.ordered),
        teams: records(Team.ordered),
        accounts: { asset: class_two, depreciation: class_two, expense: records(GeneralAccount.actives.in_class(6).ordered, :to_s) },
        default_expense_code: FixedAsset::DEFAULT_EXPENSE_CODE,
        urls: { index: view.finance_fixed_assets_path(legal_entity_id: asset.legal_entity_id), create: view.finance_fixed_assets_path,
                update: (view.finance_fixed_asset_path(asset) if asset.persisted?),
                destroy: (view.finance_fixed_asset_path(asset) if asset.persisted? && asset.depreciations.empty?) }
      }
    end

    private

    def year_props(year, posting)
      { id: year.id, label: year.label, ends_on: long_date(year.ends_on), closed: year.closed?,
        due: { count: posting.rows.size, cents: posting.total_cents, catch_ups: posting.rows.count(&:catch_up?) } }
    end

    def row(asset, year)
      done = year && asset.depreciation_for(year)
      {
        id: asset.id, name: asset.name, account_code: asset.general_account.code, team_name: asset.team&.name,
        disposed_on: long_date(asset.disposed_on), acquired_on: long_date(asset.acquired_on), acquisition_cents: asset.acquisition_cents,
        useful_life_years: asset.useful_life_years, depreciated_cents: asset.depreciated_cents, net_cents: asset.net_book_value_cents,
        done_cents: done&.amount_cents, due_cents: year && !done ? asset.depreciation_due_cents(year) : 0,
        edit_url: view.edit_finance_fixed_asset_path(asset),
        cancel_url: (view.finance_cancel_fixed_asset_depreciation_path(done) if done && !year.closed?)
      }
    end
  end
end
