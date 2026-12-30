# L'équipe ajoute une activité à un séjour sans passer par les créneaux des
# porteurs (Michael, 2026-12-30). Le créneau existe toujours derrière, parce que
# l'agenda, les relevés et les rappels y lisent le jour et l'heure ; `for_group`
# dit qu'il n'appartient qu'à ce groupe et ne se propose jamais au public.
class AddForGroupToExperienceAvailabilities < ActiveRecord::Migration[8.1]
  def change
    add_column :experience_availabilities, :for_group, :boolean, default: false, null: false
  end
end
