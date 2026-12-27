# Les réservations Airbnb sur l'agenda (Michael, 2026-12-27) : chaque hébergement
# porte l'adresse .ics de son annonce, relue régulièrement (`Airbnb::SyncLodging`).
class CreateAirbnbReservations < ActiveRecord::Migration[8.1]
  def change
    change_table :lodgings, bulk: true do |t|
      t.string :airbnb_ical_url
      # Dernier essai, dernière réussite, et ce qui a coincé depuis.
      t.datetime :airbnb_checked_at
      t.datetime :airbnb_synced_at
      t.string :airbnb_sync_error
    end

    create_table :airbnb_reservations do |t|
      t.references :lodging, null: false, foreign_key: true
      t.string :external_id, null: false
      t.string :code
      t.date :from_date, null: false
      t.date :to_date, null: false
      t.string :url
      t.timestamps

      t.index %i[lodging_id external_id], unique: true
      t.index :from_date
    end
  end
end
