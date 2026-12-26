# Les devis des stages et formations (Michael, 2026-12-26) vivent dans la même
# table que ceux des mises au vert, avec leur propre série de numéros.
class AddKindToRetreatQuotes < ActiveRecord::Migration[8.1]
  def change
    add_column :retreat_quotes, :kind, :string, null: false, default: "retreat"
  end
end
