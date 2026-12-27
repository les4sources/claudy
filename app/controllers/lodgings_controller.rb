# Paramètres › Hébergements : le lien entre un hébergement et son annonce Airbnb
# (Michael, 2026-12-27). Le reste de la fiche se règle ailleurs (Tarifs).
class LodgingsController < InertiaController
  include SettingsReactScreen

  before_action :set_lodging, only: %i[edit update]

  def index
    render inertia: page_props.index
  end

  def edit
    render inertia: page_props.form(@lodging)
  end

  # Le calendrier est lu tout de suite : un mauvais lien se voit maintenant, pas
  # le jour où une réservation manque.
  def update
    unless @lodging.update(params.require(:lodging).permit(:airbnb_ical_url))
      return refuse(@lodging, edit_lodging_path(@lodging))
    end
    return redirect_to(lodgings_path, notice: "« #{@lodging.name} » n’est plus relié à Airbnb.") if @lodging.airbnb_ical_url.nil?

    Airbnb::SyncLodging.new(@lodging).run
    @lodging.reload
    if @lodging.airbnb_sync_error
      redirect_to lodgings_path, alert: "Le lien est enregistré, mais le calendrier n’a pas pu être lu. #{@lodging.airbnb_sync_error}"
    else
      count = @lodging.airbnb_reservations.where("to_date > ?", Date.current).count
      found = count.zero? ? "aucune réservation à venir" : "#{count} #{count > 1 ? 'réservations' : 'réservation'} en cours ou à venir"
      redirect_to lodgings_path, notice: "« #{@lodging.name} » est relié à Airbnb : #{found}."
    end
  end

  private

  def set_lodging
    @lodging = Lodging.find(params[:id])
  end

  def page_props = Settings::LodgingProps.new(view: helpers)
end
