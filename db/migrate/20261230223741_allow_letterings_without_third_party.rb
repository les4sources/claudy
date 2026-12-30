# Pointer ensemble des virements internes (580000, demande de Gaëlle,
# 2026-12-29) : ce compte n'a pas de tiers, son lettrage non plus.
class AllowLetteringsWithoutThirdParty < ActiveRecord::Migration[8.1]
  def change
    change_column_null :letterings, :third_party_id, true
  end
end
