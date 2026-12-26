# Services annexes d'un séjour (Michael, 2026-10-23), depuis la fiche séjour :
# ajouter une ligne (libellé + montant, préremplie depuis un service du
# catalogue) ou la retirer.
class StayServiceLinesController < BaseController
  include StaySheetResponse

  before_action :set_stay

  def create
    service = Stays::AddServiceLine.new(stay: @stay)
    attrs = params.fetch(:stay_service_line, {})
    catalogue = Service.find_by(id: attrs[:service_id]) if attrs[:service_id].present?

    amount_cents = Stays::AddServiceLine.cents_from(attrs[:amount])

    if service.run(label: attrs[:label], amount_cents: amount_cents, service: catalogue)
      respond_with_sheet(@stay, notice: "Service « #{service.line.label} » ajouté au séjour.")
    else
      respond_with_sheet(@stay, alert: service.error_message(default: "Ajout impossible."))
    end
  rescue ServiceError => e
    respond_with_sheet(@stay, alert: e.message)
  end

  def destroy
    line = @stay.service_lines.find(params[:id])
    service = Stays::RemoveServiceLine.new(line: line)

    if service.run
      respond_with_sheet(@stay, notice: "Service « #{line.label} » retiré du séjour.")
    else
      respond_with_sheet(@stay, alert: service.error_message(default: "Retrait impossible."))
    end
  end

  private

  def set_stay
    @stay = Stay.find(params[:stay_id])
  end

  # Même menu que la fiche séjour.
  def set_presenters; end
end
