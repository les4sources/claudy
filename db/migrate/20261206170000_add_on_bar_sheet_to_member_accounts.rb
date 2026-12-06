# Fiche du bar à imprimer (Michael, 2026-12-06) : un compte actif n'a pas
# toujours sa colonne sur la feuille posée au bar (Eline, par exemple). Vrai par
# défaut : rien ne change pour les comptes existants tant qu'on ne décoche pas.
class AddOnBarSheetToMemberAccounts < ActiveRecord::Migration[8.1]
  def change
    add_column :member_accounts, :on_bar_sheet, :boolean, default: true, null: false
  end
end
