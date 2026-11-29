# Bons cadeaux des 4 Sources (Michael, 2026-11-29 : lancés pour les fêtes).
#
# Un bon est un MONTANT en euros, avec un code unique, valable deux ans. Il se
# vend en ligne (Stripe Checkout) ou à l'accueil, et s'utilise plus tard sur un
# hébergement, une salle, une activité du catalogue ou la location du matériel
# de disc-golf — jamais sur les repas.
#
# En comptabilité, un bon vendu n'est PAS une recette : c'est une dette envers
# son porteur, au compte 489100 « Bons cadeaux à honorer », jusqu'au jour où on
# l'utilise. Le compte est créé ici (même geste que la catégorie « services »
# de `revenue_mappings`) ; à faire valider par Gaëlle.
#
# La vente ne passe PAS par `payments` : cette table porte l'argent des séjours
# et du coworking, que les rapports additionnent comme des recettes. Le bon
# garde lui-même la trace de son encaissement (`paid_at`, Stripe).
class CreateGiftVouchers < ActiveRecord::Migration[8.1]
  def up
    create_table :gift_vouchers do |t|
      t.string :code, null: false
      t.string :token, null: false
      t.integer :amount_cents, null: false
      t.string :buyer_name, null: false
      t.string :buyer_email, null: false
      t.string :recipient_name
      t.text :message
      t.string :sale_channel, null: false, default: "online"
      t.string :payment_method, null: false, default: "card"
      t.datetime :paid_at
      t.date :expires_on
      t.string :stripe_checkout_session_id
      t.string :stripe_payment_intent_id
      t.datetime :purchase_email_sent_at
      # Envoi direct à la personne qui reçoit le bon, à la date choisie par
      # l'acheteur (le 24 décembre…) : tâche quotidienne `gift_vouchers:send_scheduled`.
      t.string :recipient_email
      t.date :send_on
      t.datetime :recipient_email_sent_at
      t.text :notes
      t.datetime :deleted_at

      t.timestamps
    end
    add_index :gift_vouchers, :code, unique: true
    add_index :gift_vouchers, :token, unique: true
    add_index :gift_vouchers, :paid_at
    add_index :gift_vouchers, :deleted_at
    add_index :gift_vouchers, :send_on

    execute <<~SQL
      INSERT INTO general_accounts (code, name, klass, nature, reconcilable, active, long_term, created_at, updated_at)
      SELECT '489100', 'Bons cadeaux à honorer', 4, 'liability', false, true, false, NOW(), NOW()
      WHERE NOT EXISTS (SELECT 1 FROM general_accounts WHERE code = '489100')
    SQL
  end

  def down
    drop_table :gift_vouchers
    # Le compte reste s'il a déjà servi : on ne retire que celui qu'aucune
    # écriture ni allocation ne cite.
    execute <<~SQL
      DELETE FROM general_accounts WHERE code = '489100'
        AND NOT EXISTS (SELECT 1 FROM journal_lines WHERE journal_lines.general_account_id = general_accounts.id)
        AND NOT EXISTS (SELECT 1 FROM cash_allocations WHERE cash_allocations.general_account_id = general_accounts.id)
    SQL
  end
end
