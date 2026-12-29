# La part de la personne qui cuisine (Michael, 2026-12-29) : ce qu'on lui doit
# par service, relevé et payé avec les relevés des porteurs d'activité.
class AddCookShareToKitchenAndStatements < ActiveRecord::Migration[8.1]
  def change
    # Vide = la règle des Paramètres › Cuisine ; 0 = rien à payer.
    add_column :meal_orders, :cook_fee_cents, :integer
    # Réglé autrement que par un relevé (avant que les relevés existent).
    add_column :meal_orders, :cook_settled_on, :date

    change_column_null :carrier_statement_lines, :experience_booking_id, true
    # Unique : un service n'est payé qu'une fois, comme une prestation d'activité.
    add_reference :carrier_statement_lines, :meal_order, foreign_key: true, index: { unique: true }
    add_check_constraint :carrier_statement_lines, "num_nonnulls(experience_booking_id, meal_order_id) = 1",
                         name: "carrier_statement_lines_one_source"

    # La TVA qu'ajoute la société qui facture les repas ; comprise dans le total.
    add_column :carrier_statements, :vat_rate, :decimal, precision: 5, scale: 2, default: 0, null: false
    add_column :carrier_statements, :vat_cents, :integer, default: 0, null: false
  end
end
