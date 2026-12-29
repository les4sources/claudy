module Maps
  # Le socle des pages annexes de la carte : douze mois, listes de
  # choix, lecture seule (rôle Kid).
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

    def options(hash) = hash.map { |value, label| { value: value, label: label } }
  end
end
