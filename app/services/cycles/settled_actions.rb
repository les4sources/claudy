module Cycles
  # Les actions d'un membre déjà tranchées dans un cycle : faites, passées au
  # suivant ou abandonnées, ARCHIVÉES COMPRISES. Une action cochée puis archivée
  # (« Archiver N cochées », icône d'archive) reste lisible sur la page du
  # cycle, barrée, au lieu de ne vivre que dans les archives (Michael,
  # 2026-12-09 : on les relit en fin de cycle, et pour les cycles précédents).
  #
  # Ordre : les faites d'abord, puis les passées au suivant, puis les
  # abandonnées ; dans chaque issue, l'ordre des catégories et de la liste.
  class SettledActions
    def self.for(human:, cycle:)
      human.cycle_actions.for_cycle(cycle).settled
        .includes(:team, deferred_to: :cycle)
        .order(:outcome, :category, :position, :created_at)
    end
  end
end
