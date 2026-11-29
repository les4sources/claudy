# Bons cadeaux, lot 2 (Michael, 2026-11-29) : on PAIE avec un bon.
#
# Une utilisation = un montant pris sur un bon pour un séjour ou un pack de
# coworking. Elle crée un `Payment` (moyen `gift_voucher`) sur ce qu'elle paie,
# et une écriture d'opérations diverses qui solde la dette du bon (489100) contre
# les recettes du séjour. Le solde du bon est DÉRIVÉ : montant − utilisations.
#
# `ventilation` garde la part de chaque nature de recette couverte par le bon
# (hébergement, salles…), pour que l'argent reçu ensuite sur le même séjour se
# répartisse sur ce qui reste (les repas, typiquement).
class CreateGiftVoucherRedemptions < ActiveRecord::Migration[8.1]
  def change
    create_table :gift_voucher_redemptions do |t|
      t.references :gift_voucher, null: false, foreign_key: true
      t.references :stay, foreign_key: true
      t.references :coworking_pack, foreign_key: true
      t.uuid :payment_id
      t.references :journal_entry, foreign_key: true
      t.references :user, foreign_key: true
      t.integer :amount_cents, null: false
      t.date :redeemed_on, null: false
      t.jsonb :ventilation, null: false, default: {}
      t.datetime :deleted_at

      t.timestamps
    end
    add_index :gift_voucher_redemptions, :payment_id
    add_index :gift_voucher_redemptions, :deleted_at
  end
end
