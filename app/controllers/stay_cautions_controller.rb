# Cautions d'un séjour (Michael, 2026-12-22), depuis la fiche : noter une
# caution, dire quand elle est reçue, puis rendue. Hors total du séjour.
class StayCautionsController < BaseController
  include StaySheetResponse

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
    done = case params[:step]
           when *StayCaution::RECEIVED_METHODS.keys then @caution.receive!(params[:step]) && "reçue"
           when "returned" then @caution.return! && "rendue"
           when "back" then @caution.step_back! && "revenue à l'étape précédente"
           end
    respond(notice: ("Caution « #{@caution.label} » #{done}." if done))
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

  def respond(...) = respond_with_sheet(@stay, ...)
end
