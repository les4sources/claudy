module Bookkeeping
  # Les motifs de la feuille de caisse, dans l'ordre de la liste de saisie.
  class CashMotifProps < BaseProps
    def index(motifs)
      { motifs: motifs.map { |motif| row(motif) }, urls: { new: view.new_finance_cash_motif_path } }
    end

    def form(motif)
      {
        motif: %i[label direction position general_account_id legal_entity_id team_id].index_with { |name| field(motif.public_send(name)) }
                                                                                      .merge(active: motif.active?),
        title: motif.label_was,
        directions: choices(CashMotif::DIRECTION_LABELS),
        accounts: records_with(motif.general_account, GeneralAccount.actives.ordered, :to_s),
        entities: records_with(motif.legal_entity, LegalEntity.actives.ordered),
        teams: records(Team.ordered),
        urls: { index: view.finance_cash_motifs_path, update: (view.finance_cash_motif_path(motif) if motif.persisted?) }
      }
    end

    private

    def row(motif)
      { id: motif.id, label: motif.label, position: motif.position, direction: motif.direction, direction_label: motif.direction_label,
        general_account: motif.general_account.to_s, team_name: motif.team&.name, entity_name: motif.legal_entity.name, active: motif.active?,
        urls: { edit: view.edit_finance_cash_motif_path(motif), move: view.move_finance_cash_motif_path(motif),
                toggle: motif.active? ? view.deactivate_finance_cash_motif_path(motif) : view.reactivate_finance_cash_motif_path(motif) } }
    end
  end
end
