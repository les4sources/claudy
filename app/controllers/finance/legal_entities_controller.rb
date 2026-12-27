module Finance
  # Les entités juridiques. La frontière entre elles n'est pas décorative : une
  # facture de travaux payée depuis le compte de la Fondation reste une charge de
  # la Société simple.
  #
  # Paramètres > Entités juridiques (Michael, 2026-10-30) : un référentiel qu'on
  # règle une fois, pas un écran de travail. Il a quitté la vue d'ensemble de la
  # Comptabilité, mais garde sa section d'accès : la trésorière le règle aussi.
  class LegalEntitiesController < ::InertiaController
    include SettingsReactScreen
    include PageGuideProps
    access_section :accounting

    before_action :get_entity, only: [:edit, :update, :destroy]

    def index
      render inertia: page_props.index.merge(guide: guide_props)
    end

    def new
      render inertia: page_props.form(LegalEntity.new(form: "foundation", vat_regime: "exempt"))
    end

    def create
      @entity = LegalEntity.new(entity_params)

      if @entity.save
        redirect_to finance_legal_entities_path, notice: "Entité « #{@entity.name} » créée."
      else
        refuse(@entity, new_finance_legal_entity_path)
      end
    end

    def edit
      render inertia: page_props.form(@entity)
    end

    def update
      if @entity.update(entity_params)
        redirect_to finance_legal_entities_path, notice: "Entité mise à jour."
      else
        refuse(@entity, edit_finance_legal_entity_path(@entity))
      end
    end

    def destroy
      if @entity.destroy
        redirect_to finance_legal_entities_path, notice: "Entité supprimée."
      else
        # Le motif est construit par le décorateur : il nomme ce qui bloque et,
        # quand seuls des exercices vides bloquent, dit le geste qui débloque.
        redirect_to finance_legal_entities_path, alert: @entity.decorate.deletion_refusal
      end
    end

    private

    def page_props = ::Settings::LegalEntityProps.new(view: helpers)

    def get_entity = @entity = LegalEntity.find(params[:id])

    def entity_params
      params.require(:legal_entity).permit(:name, :form, :vat_regime, :vat_number, :active)
    end
  end
end
