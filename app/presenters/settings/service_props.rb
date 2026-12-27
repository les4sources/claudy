module Settings
  class ServiceProps < BaseProps
    def index
      {
        services: Service.order(:name).includes(:human).map do |service|
          { id: service.id, name: service.name, url: view.edit_service_path(service), photo_url: photo(service),
            provider: service.human&.name, price_cents: service.price_cents }
        end,
        new_url: view.new_service_path
      }
    end

    def form(service)
      {
        service: { name: field(service.name), summary: field(service.summary), price_cents: service.price_cents,
                   general_account_id: field(service.general_account_id), human_id: service.human_id,
                   photo_url: photo(service), description_html: rich_html(service.description) },
        accounts: records_with(service.general_account, GeneralAccount.in_class(7).actives.ordered, :to_s),
        people: (Human.order(:name).to_a | [service.human].compact).map { |human| pick(human) },
        editor: editor,
        **form_shell(service, index: view.services_path)
      }
    end
  end
end
