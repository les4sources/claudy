# frozen_string_literal: true

module GatheringCategories
  # Les types de rassemblements pour les écrans React (`gathering_categories/*`).
  class PageProps
    def initialize(view:)
      @view = view
    end

    def index
      {
        categories: GatheringCategory.ordered.map { |category| row(category) },
        urls: { gatherings: view.gatherings_path, new: view.new_gathering_category_path }
      }
    end

    def form(category)
      {
        category: {
          name: category.name.to_s,
          kind: category.kind,
          color: Gatherings::Palette.key(category.color).to_s,
          default_start_time: category.default_start_time&.strftime("%H:%M").to_s,
          default_duration_minutes: category.default_duration_minutes.to_s,
          options: category.enabled_options.map { |option| GatheringCategory::OPTIONS.dig(option, :column) }
        },
        kinds: GatheringCategory::KINDS.map { |value, kind| { value: value, label: kind[:label], hint: kind[:hint] } },
        colors: Gatherings::Palette.options,
        options: GatheringCategory::OPTIONS.values.map { |option| { value: option[:column], label: option[:label], hint: option[:hint] } },
        persisted: category.persisted?,
        urls: { index: view.gathering_categories_path, gatherings: view.gatherings_path,
                submit: category.persisted? ? view.gathering_category_path(category) : view.gathering_categories_path }
      }
    end

    private

    attr_reader :view

    def row(category)
      {
        id: category.id,
        name: category.name,
        color: Gatherings::Palette.css(category.color),
        url: view.edit_gathering_category_path(category),
        kind: category.kind_label,
        starts_at: ShortHour.call(category.default_start_time&.strftime("%H:%M")),
        duration: duration(category.default_duration_minutes),
        options: category.enabled_options.map { |option| GatheringCategory::OPTIONS.dig(option, :short) }
      }
    end

    # « 1h30 », « 6h », « 45 min ».
    def duration(minutes)
      return if minutes.blank?
      return "#{minutes} min" if minutes < 60

      ShortHour.call(format("%02d:%02d", minutes / 60, minutes % 60))
    end
  end
end
