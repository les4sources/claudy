# Reporting › Site web : les statistiques de visites de www.les4sources.be,
# mesurées sans cookie (2026-10-03). Écran React ; données : `SiteStats::PageProps`.
class SiteStatsController < InertiaController
  include ReportingScreen

  def show
    SiteVisitSalt.purge_before!(Time.zone.today)
    render inertia: SiteStats::PageProps.new(SiteStats::Report.new(period: params[:period]), view: helpers).to_h
  end
end
