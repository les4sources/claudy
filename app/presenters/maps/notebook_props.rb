module Maps
  # Le carnet de gestion : les tâches de l'année, mois par mois
  # (`MapTasksController#index`). Une tâche de mars et d'octobre est dans les deux.
  class NotebookProps < BaseProps
    def page(tasks:, sector:)
      {
        months: months { |month| { tasks: tasks.select { |t| t.months.include?(month) }.map { |t| task(t) } } },
        undated: tasks.select { |t| t.months.empty? }.map { |t| task(t) },
        current_month: Date.current.month,
        sectors: [[nil, "Toutes"], *MapTask::SECTORS].map do |key, label|
          { label: label, href: view.map_carnet_path(sector: key), current: sector == key }
        end
      }
    end

    private

    def task(record)
      {
        id: record.id,
        label: record.label,
        detail: [record.sector_label, record.frequency].compact_blank.join(" · "),
        months: record.months,
        notes: record.notes.presence,
        subject: { name: record.subject_name, url: subject_url(record.subject) }
      }
    end

    # Le porteur, sur la carte ; une plante pas encore placée ouvre sa fiche.
    def subject_url(subject)
      subject.is_a?(Plant) ? view.plant_on_map_path(subject) : view.map_path(feature: subject.id)
    end
  end
end
