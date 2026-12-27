# Le journal des paiements et la fiche d'un paiement (`Payments::PageProps`). Un
# paiement s'ajoute, se corrige et se supprime depuis la fiche de son séjour
# (`StayPaymentsController`).
class PaymentsController < InertiaController
  def index
    render inertia: page_props.index(year: params[:annee])
  end

  def show
    render inertia: page_props.show(Payment.find(params[:id]))
  end

  private

  def page_props = Payments::PageProps.new(view: helpers)
end
