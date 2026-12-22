# Back-office des mises au vert (Michael, 2026-12-22) : souhaits d'activités,
# cautions, nombre de personnes du séjour, draps compris, tarif minimum.
class PrepareBackOfficeForRetreats < ActiveRecord::Migration[8.1]
  def change
    # Le nombre de personnes vivait sur l'hébergement : un séjour sans nuitée
    # (journée de mise au vert, salle seule) n'en gardait aucune trace.
    add_column :stays, :adults, :integer
    add_column :stays, :children, :integer
    # Draps compris dans le prix : comptés et préparés, facturés 0 €.
    add_column :stays, :linen_included, :boolean, null: false, default: false

    # « 10 €/pers., minimum 50 € » (découverte du disc-golf).
    add_column :experiences, :minimum_price_cents, :integer

    create_table :stay_activity_wishes do |t|
      t.references :stay, null: false, foreign_key: true
      t.references :experience, null: false, foreign_key: true
      # Vide tant que le souhait n'est pas placé.
      t.references :experience_booking, foreign_key: { on_delete: :nullify }
      t.integer :participants
      t.date :wished_on
      t.string :starts_at
      t.text :notes
      t.datetime :deleted_at, index: true
      t.timestamps
    end

    create_table :stay_cautions do |t|
      t.references :stay, null: false, foreign_key: true
      t.string :label, null: false
      t.integer :amount_cents, null: false
      t.datetime :received_at
      t.string :received_method
      t.datetime :returned_at
      t.text :notes
      t.datetime :deleted_at, index: true
      t.timestamps
    end
  end
end
