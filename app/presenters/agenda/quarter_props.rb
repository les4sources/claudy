# frozen_string_literal: true

module Agenda
  # Le planning de trois mois des Sourciers pour l'écran React
  # (`sourciers_agenda/show`). Ce qui va où est décidé par
  # `Agenda::GatheringQuarter` ; ici, on le met en mots et en couleurs.
  class QuarterProps
    PREVIEW_LENGTH = 120

    def initialize(quarter:, categories:, view:, today: Date.current)
      @quarter = quarter
      @categories = categories
      @view = view
      @today = today
    end

    def to_h
      {
        title: title(quarter.first),
        jump: (-1..1).map { |offset| jump(quarter.first >> (3 * offset), current: offset.zero?) },
        months: quarter.months.map { |month| month(month) },
        # Ajouter depuis un jour : réservé à qui écrit dans l'espace des Sourciers.
        add: (add if view.section_writable?(:full))
      }
    end

    private

    attr_reader :quarter, :categories, :view, :today

    # « Janvier – mars 2027 », « Décembre 2026 – février 2027 ».
    def title(first)
      last = first >> 2
      start = view.l(first, format: first.year == last.year ? "%B" : "%B %Y").capitalize
      "#{start} – #{view.l(last, format: '%B %Y').downcase}"
    end

    def jump(first, current:)
      label = [first, first >> 2].map { |date| view.l(date, format: "%b").capitalize }.join(" – ")
      { label: label, title: title(first), href: view.sourciers_agenda_path(date: first.iso8601), current: current }
    end

    def month(month)
      { id: month.first.iso8601, name: view.l(month.first, format: "%B").capitalize, days: month.days.map { |day| day(day) } }
    end

    def day(day)
      date = day.date
      {
        date: date.iso8601,
        number: date.day,
        weekday: view.l(date, format: "%a").capitalize.first(2),
        title: view.l(date, format: "%A %-d %B").capitalize,
        monday: date.monday?,
        weekend: date.on_weekend?,
        today: date == today,
        # Les mois déjà passés se consultent : seul le mois en cours s'efface.
        past: date < today && date >= today.beginning_of_month,
        off: day.backdrop,
        cycle: (cycle(day.cycle, date) if day.cycle),
        bars: day.bars.map { |period| bar(period, date) if period },
        labels: day.labels.map { |label| label(label, date) }
      }
    end

    def cycle(cycle, date)
      dates = [cycle.start_date, cycle.end_date].map { |limit| view.l(limit, format: "%-d %b") }.join(" → ")
      { label: "#{cycle.name} · #{dates}", first: cycle.start_date == date, last: cycle.end_date == date }
    end

    def bar(period, date)
      { name: short_name(period.gathering), color: color(period.gathering), quiet: period.quiet.present?, first: period.from == date, last: period.to == date }
    end

    def label(label, date)
      gathering = label.gathering
      starts = gathering.starts_at
      {
        id: gathering.id,
        kind: label.kind,
        name: short_name(gathering),
        color: color(gathering),
        url: view.gathering_path(gathering),
        time: (hour(starts) if label.kind == :moment && starts.to_date == date && !gathering.full_day?),
        ends_on: (view.l(label.ends_on, format: label.ends_on.month == date.month ? "%-d" : "%-d %b") if label.ends_on),
        details: (details(gathering) unless label.kind == :backdrop)
      }
    end

    # Ce que dit l'infobulle, avant d'ouvrir la fiche.
    def details(gathering)
      record = gathering.object
      {
        category: record.gathering_category&.name,
        moment: Gatherings::Moment.new(record).label,
        location: record.location.presence,
        notes: view.truncate(record.notes&.to_plain_text.to_s.squish, length: PREVIEW_LENGTH, separator: " ", escape: false).presence
      }
    end

    def add
      {
        url: view.quick_create_gatherings_path,
        new_url: view.new_gathering_path,
        from: quarter.first.iso8601,
        groups: GatheringCategory::KINDS.filter_map do |kind, nature|
          choices = categories.select { |category| category.kind == kind }
          { label: nature[:plural], categories: choices.map { |category| category_choice(category) } } if choices.any?
        end
      }
    end

    def category_choice(category)
      { id: category.id, name: category.name, color: Gatherings::Palette.css(category.color),
        hour: category.default_start_time ? hour(category.default_start_time) : "à préciser" }
    end

    # La date se lit déjà dans la grille : sans nom, celui de sa catégorie.
    def short_name(gathering) = gathering.object.name.presence || gathering.object.gathering_category&.name || "Rassemblement"
    def color(gathering) = Gatherings::Palette.css(gathering.object.gathering_category&.color)
    def hour(time) = ShortHour.call(time.strftime("%H:%M"))
  end
end
