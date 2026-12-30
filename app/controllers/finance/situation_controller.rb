module Finance
  # La Situation financière (Michael, 2026-11-12) : la page des administrateurs,
  # sortie de la Comptabilité pour que chacun ait la sienne. Les comptables
  # travaillent en Comptabilité (« À faire »), les Sourciers lisent ici comment
  # va chaque structure, ce qui l'attend et ce qu'il faut trancher ensemble.
  #
  # Réservée aux Sourciers (`Access::EXCLUSIVE`) :
  # tous les chiffres viennent de `Finance::Overview`, qui lit les briques
  # existantes ; cette page n'en calcule aucun.
  class SituationController < ::InertiaController
    include PageGuideProps

    access_section :situation
    breadcrumb "Situation financière", :finance_situation_path, match: :exact

    # `detail` (la liste derrière un montant) ne se charge qu'au clic, avec
    # `?detail=incoming&structure=1`.
    def show
      @situation_view = :overview
      loans = Finance::Loans.new
      overview = Finance::Overview.new(loans: loans, verdicts: Finance::SpendingVerdict.for_all(loans: loans))
      focus = overview.find(params[:entity]) if params[:entity].present?

      render inertia: Situation::PageProps.new(view: helpers, overview: overview, focus: focus).show
                                          .merge(guide: guide_props, detail: InertiaRails.optional { verdict_detail })
    end

    # Ce que la TVA de la SRL prend sur la part des 4 Sources (Michael,
    # 2026-12-30), sur l'année demandée.
    def vat_cost
      @situation_view = :vat_cost
      breadcrumb "Coût de la TVA", finance_situation_vat_cost_path
      year = params[:year].to_s.match?(/\A20\d{2}\z/) ? params[:year].to_i : Date.current.year
      render inertia: Situation::VatCostProps.new(view: helpers, year: year).to_h
    end

    private

    def verdict_detail
      part = params[:detail].presence_in(Situation::VerdictDetail::PARTS)
      return if part.nil?

      verdict = Finance::SpendingVerdict.new(legal_entity: LegalEntity.actives.find(params[:structure]))
      Situation::VerdictDetail.new(view: helpers, verdict: verdict, part: part).to_props
    end
  end
end
