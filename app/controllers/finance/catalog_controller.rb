module Finance
  # Catalogue du bar et du cellier (issue #157).
  #
  # L'écran d'impression sert deux publics : la liste SOURCIER, affichée au bar,
  # ne montre jamais le prix d'achat — c'est le seul chiffre qui n'a rien à
  # faire sur un mur.
  #
  # Écrans React (`Catalog::PageProps`), sauf les deux pages à imprimer.
  class CatalogController < ::InertiaController
    include AccountsReactScreen

    before_action :get_item, only: [:show, :edit, :update, :destroy]

    def index
      channel = params[:channel].presence
      term = params[:q].presence
      items = CatalogItem.ordered.for_channel(channel).matching(term).includes(:catalog_prices, :consignor)

      render inertia: page_props.index(items, channel: channel, term: term)
    end

    def show
      render inertia: page_props.show(@item, prices: @item.catalog_prices.most_recent_first.includes(:third_party),
                                             suppliers: ThirdParty.suppliers.actives.ordered)
    end

    def new
      item = CatalogItem.new(channel: params[:channel].presence || "bar")
      render inertia: page_props.form(item, consignors: consignors_for(item))
    end

    def create
      item = CatalogItem.new(item_params)

      if item.save
        redirect_to finance_catalog_path(item), notice: "L'article « #{item.name} » a été créé."
      else
        redirect_to new_finance_catalog_path, inertia: { errors: form_errors(item) }
      end
    end

    def edit
      render inertia: page_props.form(@item, consignors: consignors_for(@item))
    end

    def update
      if @item.update(item_params)
        redirect_to finance_catalog_path(@item), notice: "L'article a été mis à jour."
      else
        redirect_to edit_finance_catalog_path(@item), inertia: { errors: form_errors(@item) }
      end
    end

    def destroy
      @item.soft_delete!(validate: false)
      redirect_to finance_catalog_index_path, notice: "L'article « #{@item.name} » a été retiré."
    end

    # Listes imprimables. `audience=member` est affichée au bar : elle ne porte
    # ni prix d'achat ni prix de référence.
    def print
      @audience = params[:audience] == "public" ? "public" : "member"
      @channel = params[:channel].presence
      @items = CatalogItem.ordered.active.for_channel(@channel).includes(:catalog_prices)
      @items = CatalogItemDecorator.decorate_collection(@items)

      render layout: "print"
    end

    # Fiche du bar du mois, à imprimer et poser au bar : une ligne par article
    # actif du canal Bar, une colonne par compte sourcier (`Catalog::BarSheet`).
    # `month=AAAA-MM`, le mois en cours par défaut.
    def bar_sheet
      @sheet = Catalog::BarSheet.new(month: Catalog::BarSheet.parse_month(params[:month]))

      render layout: "print"
    end

    # Prérempli du formulaire de palier : le générateur PROPOSE, l'humain
    # décide. Répond en JSON pour que la saisie du prix d'achat mette à jour les
    # champs sans recharger la page.
    def suggest_price
      proposal = Catalog::BuildPrice.new(
        channel: params[:channel],
        purchase_price_cents: cents_from(params[:purchase]),
        on: params[:on].presence&.to_date || Date.current
      ).run!

      render json: {
        member_price: proposal.member_price_cents&./(100.0),
        recommended_public_price: proposal.recommended_public_price_cents&./(100.0)
      }
    end

    private

    def page_props = Catalog::PageProps.new(view: helpers)

    def get_item
      @item = CatalogItem.find(params[:id])
    end

    # Le sélecteur d'artisan ne sert qu'au canal « Artisanat ». Les artisans
    # inactifs n'y sont pas, sauf celui déjà rattaché à l'article ouvert — sans
    # quoi l'éditer le détacherait en silence.
    def consignors_for(item) = Consignor.actives.ordered.to_a | [item.consignor].compact

    def cents_from(raw)
      value = raw.to_s.strip.tr(",", ".")
      return nil unless value.match?(/\A\d+(\.\d+)?\z/)

      (value.to_f * 100).round
    end

    def item_params
      params.require(:catalog_item).permit(:name, :channel, :category, :unit, :reference, :active, :consignor_id)
    end
  end
end
