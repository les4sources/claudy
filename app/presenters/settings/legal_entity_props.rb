module Settings
  # Paramètres › Entités juridiques. Ce que chaque entité porte se lit dans la
  # liste : une entité à zéro partout se supprime.
  class LegalEntityProps < BaseProps
    def index
      # Une requête groupée : charger les écritures pour les compter ferait
      # remonter toute la comptabilité pour afficher un nombre.
      entries = JournalEntry.group(:legal_entity_id).count
      {
        entities: LegalEntity.ordered.includes(:fiscal_years, :cash_accounts).map do |entity|
          { id: entity.id, name: entity.name, active: entity.active?, form: entity.form_label,
            vat_regime: entity.vat_regime_label, vat_number: entity.vat_number.presence,
            fiscal_years: entity.fiscal_years.size, cash_accounts: entity.cash_accounts.size,
            entries: entries.fetch(entity.id, 0),
            urls: { edit: view.edit_finance_legal_entity_path(entity), destroy: view.finance_legal_entity_path(entity),
                    fiscal_years: view.finance_fiscal_years_path(legal_entity_id: entity.id),
                    cash_accounts: view.finance_cash_accounts_path } }
        end,
        new_url: view.new_finance_legal_entity_path
      }
    end

    def form(entity)
      {
        entity: { name: field(entity.name), form: entity.form, vat_regime: entity.vat_regime,
                  vat_number: field(entity.vat_number), active: entity.active },
        forms: choices(LegalEntity::FORM_LABELS),
        vat_regimes: choices(LegalEntity::VAT_REGIME_LABELS),
        persisted: entity.persisted?,
        urls: { index: view.finance_legal_entities_path,
                submit: entity.persisted? ? view.finance_legal_entity_path(entity) : view.finance_legal_entities_path }
      }
    end
  end
end
