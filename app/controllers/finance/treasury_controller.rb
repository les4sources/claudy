module Finance
  # La trésorerie de la Fondation, en détail : la courbe, les comptes, ce qui
  # doit rentrer, ce qui doit sortir, et les vieux restes dus à assainir. Écran
  # React ; les données viennent de `Bookkeeping::TreasuryProps`.
  class TreasuryController < ::InertiaController
    include AccountingReactScreen

    def show
      render inertia: Bookkeeping::TreasuryProps.new(view: helpers, treasury: Finance::Treasury.for_foundation)
                                                .show.merge(guide: guide_props)
    end
  end
end
