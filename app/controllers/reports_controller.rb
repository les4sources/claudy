# Reporting › Finances, Activités et la page d'un hébergement. Écrans React
# (`app/frontend/pages/reports/*`) ; les chiffres se préparent dans
# `Reports::OverviewProps`, `Reports::ActivitiesProps` et `Reports::LodgingProps`.
#
# Le bilan de la cuisine vit sous Cuisine (`Kitchen::ReportingController`),
# `/reports/kitchen` y redirige.
class ReportsController < InertiaController
  include ReportingScreen

  def index
    render inertia: Reports::OverviewProps.new(year: report_year, view: helpers).to_h
  end

  def activities
    render inertia: Reports::ActivitiesProps.new(year: report_year, view: helpers).to_h
  end

  def lodging
    @lodging = Lodging.find(params[:id])
    render inertia: Reports::LodgingProps.new(@lodging, year: report_year, view: helpers).to_h
  end
end
