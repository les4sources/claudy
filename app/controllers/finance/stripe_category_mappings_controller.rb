module Finance
  # Où va une catégorie de ventes Stripe (epic #250, phase 2).
  #
  # La correspondance se décidait jusqu'ici au rake, depuis le serveur. C'est une
  # décision de gestion — « le pain va en 700100, pôle Épicerie » — elle n'a rien
  # à faire derrière un accès SSH.
  #
  # Pas de `destroy` dur : une correspondance se retire en douceur (soft-delete),
  # parce que les lignes déjà affectées portent une COPIE de ses attributs et
  # doivent rester relisibles. Écrans React ; les données viennent de
  # `Bookkeeping::StripeProps`.
  class StripeCategoryMappingsController < ::InertiaController
    include AccountingReactScreen

    before_action :get_mapping, only: %i[edit update destroy]

    def new
      render inertia: page_props.form(StripeCategoryMapping.new(account_key: params[:account_key],
                                                                category: params[:category].presence))
    end

    def create
      @mapping = StripeCategoryMapping.new(mapping_params)

      if @mapping.save
        redirect_to finance_stripe_path, notice: "Correspondance enregistrée."
      else
        redirect_to new_finance_stripe_category_mapping_path(account_key: @mapping.account_key, category: @mapping.category),
                    inertia: { errors: form_errors(@mapping) }
      end
    end

    def edit
      render inertia: page_props.form(@mapping)
    end

    def update
      if @mapping.update(mapping_params)
        redirect_to finance_stripe_path, notice: "Correspondance mise à jour."
      else
        redirect_to edit_finance_stripe_category_mapping_path(@mapping), inertia: { errors: form_errors(@mapping) }
      end
    end

    def destroy
      @mapping.soft_delete!
      redirect_to finance_stripe_path,
                  notice: "Correspondance retirée — les lignes déjà affectées gardent la leur."
    end

    private

    def page_props = Bookkeeping::StripeProps.new(view: helpers)

    def get_mapping
      @mapping = StripeCategoryMapping.find(params[:id])
    end

    # `category` vide vaut « sans catégorie » — le modèle normalise en `nil`,
    # et c'est une valeur légitime, pas un champ oublié.
    def mapping_params
      params.require(:stripe_category_mapping)
            .permit(:account_key, :category, :general_account_id, :team_id, :legal_entity_id, :notes)
    end
  end
end
