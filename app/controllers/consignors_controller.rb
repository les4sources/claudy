# Paramètres > Dépôt-vente (epic #248, phase 1) : le carnet des artisans qui
# déposent des produits à l'épicerie. Pas de destruction — on désactive, pour
# que les relevés passés (phase 2) gardent leur artisan.
class ConsignorsController < InertiaController
  include SettingsReactScreen

  before_action :get_consignor, only: %i[edit update deactivate reactivate sheet]

  def index
    render inertia: page_props.index
  end

  def new
    render inertia: page_props.form(Consignor.new(settlement_mode: "transfer", starts_on: Date.current))
  end

  def create
    @consignor = Consignor.new(consignor_params)

    if @consignor.save
      seed_allocation_rule
      redirect_to consignors_path, notice: "L'artisan « #{@consignor.name} » a été ajouté."
    else
      refuse(@consignor, new_consignor_path)
    end
  end

  def edit
    render inertia: page_props.form(@consignor)
  end

  # Sa feuille du carnet Artisanat (epic #359, phase 3), imprimée depuis
  # l'admin pour un artisan qui ne passe pas par son espace.
  def sheet
    @qr = Shop::EpcQrCode.new(communication: @consignor.sheet_communication)
    @printed_on = Date.current
    @number = @consignor.next_sheet_number! if @qr.configured?
    render "shop/sheets/consignor", layout: "print_sheet"
  end

  def update
    if @consignor.update(consignor_params)
      seed_allocation_rule
      redirect_to consignors_path, notice: "L'artisan « #{@consignor.name} » a été mis à jour."
    else
      refuse(@consignor, edit_consignor_path(@consignor))
    end
  end

  def deactivate
    @consignor.update(active: false)
    redirect_to consignors_path, notice: "Le contrat de « #{@consignor.name} » est désactivé."
  end

  def reactivate
    @consignor.update(active: true)
    redirect_to consignors_path, notice: "Le contrat de « #{@consignor.name} » est réactivé."
  end

  private

  # Un artisan avec accès à l'espace a sa règle « ARTISANAT <PRÉNOM> » (epic
  # #359, phase 4) : ses virements se proposent d'eux-mêmes au rapprochement.
  # Idempotent — à la modification, rien ne bouge si la règle existe déjà.
  def seed_allocation_rule
    return unless @consignor.active? && @consignor.portal_enabled?

    Shop::SeedAllocationRules.new.for_consignor(@consignor)
  end

  def get_consignor
    @consignor = Consignor.find(params[:id])
  end

  def page_props = Settings::ConsignorProps.new(view: helpers)

  # `iban` vide ne doit pas écraser un IBAN existant par une chaîne vide quand
  # le mode passe à `invoice` : la validation de présence ne vaut qu'en
  # `transfer`, donc on laisse passer — l'IBAN reste disponible si l'artisan
  # repasse au virement.
  def consignor_params
    params.require(:consignor).permit(:name, :email, :human_id, :third_party_id,
                                      :commission_percent, :settlement_mode, :iban,
                                      :starts_on, :ends_on, :active, :notes,
                                      :portal_enabled)
  end
end
