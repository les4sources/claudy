module Settings
  class EventCategoryProps < BaseProps
    def index
      {
        categories: EventCategory.order(:name).map do |category|
          { id: category.id, name: category.name, url: view.edit_event_category_path(category),
            color: category.color, pole: category.pole_label, slug: category.slug }
        end,
        urls: { events: view.events_path, new: view.new_event_category_path }
      }
    end

    def form(category)
      shell = form_shell(category, index: view.event_categories_path)
      {
        category: { name: field(category.name), color: category.color.presence || EventCategory::DEFAULT_COLOR,
                    pole: field(category.pole), slug: category.slug.presence },
        poles: EventCategory::POLES.map { |pole| { value: pole, label: EventCategory::POLE_LABELS[pole] } },
        **shell, urls: shell[:urls].merge(events: view.events_path)
      }
    end
  end
end
