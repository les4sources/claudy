# frozen_string_literal: true

module Agenda
  # Les lignes fixes des gîtes dans l'agenda (Michael, 2027-01-01) : la Hulotte
  # en haut, la Chevêche en bas, comme dans la maison, et le Grand-Duc sur les
  # deux. Né d'une erreur d'accueil : un groupe de la Hulotte avait reçu tout le
  # Grand-Duc.
  #
  # Rien n'est écrit en dur : les lignes sont les gîtes qui COMPOSENT un autre
  # gîte (`LodgingComposition`), l'étage le plus haut d'abord. Sans composition,
  # l'agenda n'a pas de lignes fixes.
  class Gites
    # Un gîte d'une seule ligne. `name` sans son article : « Hulotte ».
    Row = Struct.new(:id, :name, :room_ids, keyword_init: true)

    # Ce qu'un groupe occupe une nuit donnée. `rows` : les lignes touchées ;
    # `label` : « Hulotte seule », « Grand-Duc entier », « Hulotte · Lavande ».
    Stretch = Struct.new(:rows, :label, :family, keyword_init: true)

    FAMILIES = { /hulotte/i => :hulotte, /chev[eê]che/i => :cheveche }.freeze

    def rows
      @rows ||= whole ? components.map { |lodging| row_for(lodging) } : []
    end

    def any? = rows.any?

    # Les chambres de ces lignes, pour trier ce qui se range ici.
    def room_ids = @room_ids ||= rows.flat_map(&:room_ids).to_set

    def name_of(index) = rows[index].name

    # Les nuits fermées à la location (`Unavailability`), du gîte ou de la maison
    # entière : sans personne, mais pas libres pour autant.
    def closed_nights(index, dates)
      @closed ||= {}
      @closed[[index, dates]] ||= Unavailability.where(lodging_id: [rows[index].id, whole.id], date: dates).pluck(:date).uniq
    end

    # Ce que couvrent ces chambres, une nuit. Les noms des
    # chambres prises, dits seulement quand un gîte n'est pas pris en entier.
    def stretch(taken)
      ids = taken.map(&:room_id).to_set
      touched = rows.each_index.select { |index| rows[index].room_ids.any? { |id| ids.include?(id) } }
      full = touched.all? { |index| rows[index].room_ids.all? { |id| ids.include?(id) } }
      Stretch.new(rows: touched, label: label(touched, full, taken), family: family(touched))
    end

    private

    # Le gîte entier : le seul qui en réunit d'autres.
    def whole
      return @whole if defined?(@whole)

      @whole = Lodging.joins(:lodging_compositions).order(:id).first
    end

    def components
      whole.composed_of_lodgings.includes(:rooms).sort_by { |lodging| [-(lodging.rooms.map { |room| room.level.to_i }.max || 0), lodging.id] }
    end

    def row_for(lodging)
      Row.new(id: lodging.id, name: short(lodging.name), room_ids: lodging.rooms.map(&:id))
    end

    def label(touched, full, taken)
      everything = touched.size == rows.size
      return "#{everything ? short(whole.name) : rows[touched.first].name} #{everything ? 'entier' : 'seule'}" if full

      rooms = taken.filter_map { |reservation| reservation.room&.name }.uniq.sort.join(", ")
      [touched.map { |index| rows[index].name }.join(" et "), rooms.presence].compact.join(" · ")
    end

    # La couleur : chaque gîte la sienne, le Grand-Duc celle des deux réunis.
    def family(touched)
      return :grandduc if touched.size > 1

      FAMILIES.find { |pattern, _| rows[touched.first].name.match?(pattern) }&.last || :lodging
    end

    def short(name) = name.to_s.sub(/\A(la|le|les|l['’])\s*/i, "")
  end
end
