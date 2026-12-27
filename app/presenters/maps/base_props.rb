module Maps
  # Le socle des pages annexes de la carte : douze mois, plantes, liens vers la
  # carte, lecture seule (rôle Kid).
  class BaseProps
    def initialize(view:)
      @view = view
    end

    private

    attr_reader :view

    def can_edit = view.map_editable?

    # Les douze mois, celui qui court repéré ; le bloc rend ce qu'ils portent.
    def months
      MapTask::MONTHS.map do |month|
        { number: month, name: MapTask.month_name(month), abbr: MapTask.month_abbr(month) }.merge(yield(month))
      end
    end

    # Les fenêtres de récolte d'une plante ou d'une espèce.
    def windows(records) = records.map { |window| { part: window.part, months: window.months } }

    def parts = PlantHarvestWindow::PARTS.map { |value, label| { value: value, label: label } }

    # `url` : son point sur la carte, ou sa fiche ouverte si elle n'est pas placée.
    # Les photos doivent être préchargées (`with_attached_photos`).
    def plant(record)
      thumb = record.photos.any? && record.first_photo_thumb
      {
        id: record.id,
        name: record.display_name,
        number: record.number_label,
        url: view.plant_on_map_path(record),
        placed: record.map_feature_id.present?,
        dead: record.dead?,
        thumb_url: (view.url_for(thumb) if thumb),
        stratum: record.stratum,
        health: record.health
      }
    end

    def options(hash) = hash.map { |value, label| { value: value, label: label } }
  end
end
