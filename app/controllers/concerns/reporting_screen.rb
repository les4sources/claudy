# Un écran React de la section Reporting : la barre « Reporting » de la coquille
# v2 (`layouts/components/_subnavs`) et l'année demandée. Sans
# `access_section` : réservé aux Sourciers, comme tout le Reporting.
module ReportingScreen
  extend ActiveSupport::Concern

  included do
    before_action :set_reporting_navigation
  end

  private

  def set_reporting_navigation
    @reports_view = true
    @home_view = true
  end

  def report_year = params.fetch(:year, Date.current.year).to_i
end
