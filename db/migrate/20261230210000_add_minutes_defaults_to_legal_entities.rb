# Le PV annuel des comptes (Michael, 2026-12-30) : ce qui ne change pas d'une
# année à l'autre (siège, numéro d'entreprise, lieu, administrateurs,
# présidence, secrétariat) se retrouve l'année suivante.
class AddMinutesDefaultsToLegalEntities < ActiveRecord::Migration[8.1]
  def change
    add_column :legal_entities, :minutes_defaults, :jsonb, null: false, default: {}
  end
end
