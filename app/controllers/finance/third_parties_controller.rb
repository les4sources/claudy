module Finance
  # Comptabilité > Tiers (epic #240, phase 1). Les 269 tiers de la reprise
  # Winbooks vivaient jusqu'ici sans le moindre écran : on les créait par script
  # et on ne pouvait ni les corriger, ni leur donner l'IBAN qui servira à payer
  # une facture d'achat.
  #
  # On ne SUPPRIME pas un tiers, on le désactive : des lignes d'écriture le
  # portent (`dependent: :restrict_with_error`), et une écriture de 2023 doit
  # rester lisible. Écrans React ; les données viennent de
  # `Bookkeeping::ThirdPartyProps`.
  class ThirdPartiesController < ::InertiaController
    include AccountingReactScreen

    before_action :get_third_party, only: %i[edit update deactivate reactivate]

    def index
      scope = ThirdParty.ordered.includes(:human, :customer)
      scope = scope.search(params[:q]) if params[:q].present?
      scope = scope.where(kind: params[:kind]) if ThirdParty::KINDS.include?(params[:kind])
      scope = scope.actives if params[:active] != "all"

      render inertia: page_props.index(scope, params).merge(guide: guide_props)
    end

    def new
      render inertia: page_props.form(ThirdParty.new(kind: "supplier"))
    end

    def create
      third_party = ThirdParty.new(third_party_params)

      if third_party.save
        redirect_to finance_third_parties_path, notice: "Tiers « #{third_party.name} » créé."
      else
        redirect_to new_finance_third_party_path, inertia: { errors: form_errors(third_party) }
      end
    end

    # Depuis le formulaire d'une facture (2026-09-30) : créer le fournisseur
    # sans quitter la facture en cours. Répond en JSON à la fenêtre
    # « Nouveau fournisseur », qui l'ajoute à la liste et le sélectionne.
    #
    # Un fournisseur actif qui porte déjà ce numéro de TVA est RENVOYÉ, pas
    # recréé : deux tiers pour la même TVA, c'est deux comptes fournisseurs pour
    # une même dette.
    def quick
      attrs = params.require(:third_party).permit(:name, :iban, :vat_number, :email)
      vat = MailIntake::InvoiceCandidates.normalize_vat(attrs[:vat_number])
      existing = vat && ThirdParty.actives.suppliers.find { |t| MailIntake::InvoiceCandidates.normalize_vat(t.vat_number) == vat }
      return render(json: { id: existing.id, name: existing.name, existing: true }) if existing

      third_party = ThirdParty.new(attrs.merge(kind: "supplier"))
      if third_party.save
        render json: { id: third_party.id, name: third_party.name }, status: :created
      else
        render json: { errors: third_party.errors.full_messages }, status: :unprocessable_entity
      end
    end

    def edit
      render inertia: page_props.form(@third_party)
    end

    def update
      if @third_party.update(third_party_params)
        redirect_to finance_third_parties_path, notice: "Tiers « #{@third_party.name} » mis à jour."
      else
        redirect_to edit_finance_third_party_path(@third_party), inertia: { errors: form_errors(@third_party) }
      end
    end

    def deactivate
      @third_party.update(active: false)
      redirect_to finance_third_parties_path, notice: "Tiers « #{@third_party.name} » désactivé."
    end

    def reactivate
      @third_party.update(active: true)
      redirect_to finance_third_parties_path, notice: "Tiers « #{@third_party.name} » réactivé."
    end

    private

    def page_props = Bookkeeping::ThirdPartyProps.new(view: helpers)

    def get_third_party = @third_party = ThirdParty.find(params[:id])

    # Le CODE ne se saisit pas à la création : il se dérive du nom. Le laisser à
    # la main d'un humain, c'est se retrouver avec deux tiers pour le même
    # fournisseur parce que l'un a écrit `ANTARGAZ` et l'autre `ANTAR`.
    def third_party_params
      permitted = params.require(:third_party).permit(:name, :kind, :iban, :vat_number,
                                                      :email, :notes, :active,
                                                      :human_id, :customer_id)
      permitted[:human_id] = nil if permitted[:human_id].blank?
      permitted[:customer_id] = nil if permitted[:customer_id].blank?
      permitted
    end
  end
end
