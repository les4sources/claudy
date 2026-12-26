# Admin des packs de coworking (epic #126, Phase 1).
#
# L'équipe achète un pack pour un client existant, puis pose ou annule ses
# journées. Elle n'est PAS soumise aux règles du portail client (pas de limite
# d'heure) : seules les règles de domaine (capacité 3, lun-ven, expiration,
# crédits) s'appliquent.
class CoworkingPacksController < InertiaController
  before_action :get_pack, only: [:show, :destroy]

  def index
    packs = CoworkingPack.includes(:customer, :payments, :coworking_reservations).ordered
    render inertia: page_props.index(packs)
  end

  def show
    render inertia: page_props.show(@pack)
  end

  def new
    render inertia: page_props.new
  end

  def create
    service = Coworking::CreatePack.new
    if service.run(customer_id: pack_params[:customer_id],
                   days_total: pack_params[:days_total],
                   payment_method: pack_params[:payment_method])
      redirect_to coworking_pack_path(service.pack), notice: "Le pack est créé."
    else
      redirect_to new_coworking_pack_path, inertia: { errors: { base: service.error_message } }
    end
  end

  def destroy
    @pack.soft_delete!(validate: false)
    redirect_to coworking_packs_path, notice: "Le pack a été supprimé."
  end

  private

  def get_pack
    @pack = CoworkingPack.find(params[:id])
  end

  def pack_params
    params.require(:coworking_pack).permit(:customer_id, :days_total, :payment_method)
  end

  def page_props = Coworking::PackProps.new(view: helpers)
end
