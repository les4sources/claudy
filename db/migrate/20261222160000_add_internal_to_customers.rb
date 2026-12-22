# Client INTERNE (Michael, 2026-12-22) : il occupe un lieu (Tranches de Vie dans
# la cuisine) sans être accueilli ni raccompagné. Ses séjours ne comptent ni
# comme arrivées ni comme départs.
class AddInternalToCustomers < ActiveRecord::Migration[8.1]
  def change
    add_column :customers, :internal, :boolean, null: false, default: false
  end
end
