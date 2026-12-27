# La carte du jour (epic #348, phase 3) : les gîtes et salles tracés sur la
# carte, colorés selon leur occupation au jour choisi, et le panneau du groupe
# présent quand on clique dessus.
#
# LECTURE SEULE. Aucune action ici ne modifie un séjour, une réservation ou un
# booking : la carte montre, la fiche séjour édite.
class MapVenuesController < InertiaController
  include MapSheetResponse

  access_section :map

  before_action :set_date, only: %i[occupancy show]

  # GET /map/occupancy.json?date=AAAA-MM-JJ — { date, states: { id => { state, label } } }
  def occupancy
    render json: { date: @date.iso8601, states: Maps::DayOccupancy.new(@date).states }
  end

  # GET /map/venues/:id?date=… — la fiche du groupe présent. Une section par lieu quand le tracé en représente
  # plusieurs (issue #370), gîtes puis salles.
  def show
    return if left_for_map?(feature: params[:id])

    feature = MapFeature.includes(map_feature_venues: :venue).find(params[:id])
    render_map_data({ sheet: Maps::Sheets::Venue.new(feature, date: @date, view: helpers).to_h })
  end

  # GET /map/venues/todo — les gîtes et salles pas encore tracés, rechargés
  # par la carte après chaque enregistrement.
  def todo
    names = [*Maps::Venues.untraced_lodgings, *Maps::Venues.untraced_spaces].map(&:name)
    render_map_data({ names: names })
  end

  private

  # Une date illisible retombe sur aujourd'hui plutôt qu'en erreur : c'est un
  # paramètre d'URL qu'on partage et qu'on retape à la main.
  def set_date
    @date = Date.iso8601(params[:date].to_s)
  rescue Date::Error
    @date = Date.current
  end
end
