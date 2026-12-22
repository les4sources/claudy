# Cautions d'un séjour (Michael, 2026-12-22), depuis la fiche : noter une
# caution, dire quand elle est reçue, puis rendue. Hors total du séjour : seul
# le bloc de droite (frame `stay_<id>_extras`) change.
class StayCautionsController < BaseController
  before_action :set_stay
  before_action :set_caution, only: %i[update destroy]

  def create
    attrs = params.fetch(:stay_caution, {}).permit(:label, :amount, :notes)
    caution = @stay.cautions.new(label: attrs[:label].to_s.strip, notes: attrs[:notes].presence,
                                 amount_cents: Stays::AddServiceLine.cents_from(attrs[:amount]))

    if caution.save
      respond(notice: "Caution « #{caution.label} » ajoutée.")
    else
      respond(alert: "Indique un libellé et un montant.")
    end
  rescue ServiceError => e
    respond(alert: e.message)
  end

  # `step` : cash, bank_transfer (reçue), returned (rendue), back (une étape
  # en arrière).
  def update
    case params[:step]
    when *StayCaution::RECEIVED_METHODS.keys then @caution.receive!(params[:step])
    when "returned" then @caution.return!
    when "back" then @caution.step_back!
    end
    respond
  rescue ActiveRecord::RecordInvalid => e
    respond(alert: e.record.errors.full_messages.to_sentence)
  end

  def destroy
    @caution.soft_delete!(validate: false)
    respond(notice: "Caution « #{@caution.label} » retirée.")
  end

  private

  def set_stay
    @stay = Stay.find(params[:stay_id])
  end

  def set_caution
    @caution = @stay.cautions.find(params[:id])
  end

  def respond(notice: nil, alert: nil)
    respond_to do |format|
      format.turbo_stream do
        @stay = Stay.find(@stay.id).decorate
        render turbo_stream: turbo_stream.replace("stay_#{@stay.id}_extras") {
          render_to_string(partial: "stays/extras_panel", formats: [:html], locals: { notice: notice, alert: alert })
        }
      end
      format.html { redirect_to stay_path(@stay), notice: notice, alert: alert }
    end
  end

  # Même menu que la fiche séjour.
  def set_presenters; end
end
