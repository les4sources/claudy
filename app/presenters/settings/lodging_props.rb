module Settings
  class LodgingProps < BaseProps
    def index
      {
        lodgings: Lodging.order(:id).map do |lodging|
          { id: lodging.id, name: lodging.name, url: view.edit_lodging_path(lodging), summary: lodging.summary.presence,
            airbnb: airbnb(lodging) }
        end
      }
    end

    def form(lodging)
      {
        lodging: { airbnb_ical_url: field(lodging.airbnb_ical_url) },
        name: lodging.name,
        **form_shell(lodging, index: view.lodgings_path)
      }
    end

    private

    # nil = pas d'annonce reliée.
    def airbnb(lodging)
      return if lodging.airbnb_ical_url.nil?

      { error: lodging.airbnb_sync_error,
        synced_at: (I18n.l(lodging.airbnb_synced_at, format: "%-d %B à %Hh%M") if lodging.airbnb_synced_at) }
    end
  end
end
