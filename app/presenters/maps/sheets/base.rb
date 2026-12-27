module Maps
  module Sheets
    # Ce que toutes les fiches de la carte partagent : photos, dates, tâches.
    class Base < BaseProps
      def initialize(record, view:)
        super(view: view)
        @record = record
      end

      private

      attr_reader :record

      def id = record.id
      def persisted? = record.persisted?

      # « 1er janvier 2027 ».
      def day(date) = date && view.l(date, format: "%-d %B %Y").sub(/\A1 /, "1er ")

      def time(value) = "#{day(value.to_date)} à #{value.strftime('%-Hh%M')}"

      # `alt` : ce que montre la photo, pour qui ne la voit pas.
      def photos(alt:)
        return [] unless persisted?

        record.photos.select(&:persisted?).map do |photo|
          {
            id: photo.id,
            url: view.url_for(record.class.photo_source(photo, :preview)),
            thumb_url: view.url_for(record.class.photo_source(photo, :thumb)),
            alt: alt,
            remove_url: photo_path(photo)
          }
        end
      end

      def photo_path(photo) = view.photo_map_feature_path(record, photo_id: photo.id)

      def accept = record.class.accepted_photo_types.join(",")

      def tasks
        plant = record.is_a?(::Plant)
        {
          list: record.map_tasks.ordered.map { |task| task_props(task) },
          create_url: plant ? view.plant_map_tasks_path(record) : view.map_feature_map_tasks_path(record),
          notebook_url: view.map_carnet_path(sector: ("nourricier" if plant)),
          sector: MapTask::SUBJECT_TYPES.fetch(record.class.name),
          sectors: options(MapTask::SECTORS),
          empty: if plant
                   "Aucune tâche : taille, paillage, protection, récolte… chaque geste revient au bon mois dans le carnet."
                 else
                   "Aucune tâche : la consigne ci-dessus devient un plan de travail en ajoutant ses tâches mois par mois."
                 end
        }
      end

      def task_props(task)
        { id: task.id, url: view.map_task_path(task), label: task.label, sector: task.sector, sector_label: task.sector_label,
          frequency: task.frequency.to_s, notes: task.notes.to_s, months: task.months }
      end

      # « Créé par Lou le 3 mai 2026 », « Modifié le … ».
      def audit(created, updated: nil)
        author = record.created_by && "par #{record.created_by.display_name}"
        lines = [[created, author, "le #{day(record.created_at.to_date)}"].compact.join(" ")]
        lines << "#{updated} le #{day(record.updated_at.to_date)}" if updated && record.updated_at > record.created_at + 1.second
        lines
      end
    end
  end
end
