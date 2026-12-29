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
      def day(date) = date && view.l(date, format: "%-d %B %Y")

      def time(value) = "#{day(value.to_date)} à #{value.strftime('%-Hh%M')}"

      # `alt` : ce que montre la photo, pour qui ne la voit pas. Une vidéo n'a
      # pas de miniature : la galerie en montre la première image.
      def photos(alt:)
        return [] unless persisted?

        record.photos.select(&:persisted?).map do |photo|
          video = record.class.video?(photo)
          {
            id: photo.id,
            url: video ? view.video_map_feature_path(record, photo_id: photo.id) : view.url_for(record.class.photo_source(photo, :preview)),
            thumb_url: (view.url_for(record.class.photo_source(photo, :thumb)) unless video),
            video: video,
            alt: alt,
            remove_url: photo_path(photo)
          }
        end
      end

      def photo_path(photo) = view.photo_map_feature_path(record, photo_id: photo.id)

      def accept = record.class.accepted_media_types.join(",")

      def max_size = HasMapPhotos::MAX_FILE_SIZE

      def tasks
        {
          list: record.map_tasks.ordered.map { |task| task_props(task) },
          create_url: view.map_feature_map_tasks_path(record),
          notebook_url: view.map_carnet_path,
          sector: MapTask::SUBJECT_TYPES.fetch(record.class.name),
          sectors: options(MapTask::SECTORS),
          empty: "Aucune tâche : la consigne de gestion devient un plan de travail en ajoutant ses tâches mois par mois."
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
