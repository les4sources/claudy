module Bookkeeping
  # Dettes et litiges sans facture (2026-10-13), structure par structure. Le
  # montant RETENU est celui que la trésorerie retire ; la fourchette dit
  # l'incertitude sans la masquer.
  class LiabilityProps < BaseProps
    KIND_TONES = { "debt" => "red", "dispute" => "yellow", "risk" => "neutral" }.freeze
    NOTE_LENGTH = 160
    MONEY_FIELDS = %i[claimed low high retained].freeze

    def index
      open, closed = Liability.ordered.includes(:legal_entity, :third_party, :team).partition(&:open?)
      {
        groups: open.group_by(&:legal_entity).sort_by { |entity, _| entity.name }.map { |entity, rows| group(entity, rows) },
        closed: closed.map { |liability| closed_row(liability) },
        urls: { new: view.new_finance_liability_path, treasury: view.finance_treasury_path }
      }
    end

    def form(liability)
      {
        liability: %i[label kind legal_entity_id third_party_id team_id general_account_id expected_on installments status notes]
          .index_with { |name| field(liability.public_send(name)) }
          .merge(MONEY_FIELDS.index_with { |name| liability.public_send(:"#{name}_cents") })
          .merge(paid: (liability.paid_cents if liability.paid_cents.to_i.positive?)),
        title: liability.label_was,
        kinds: Liability::KIND_LABELS.map { |value, label| { value: value, label: label, hint: Liability::KIND_HINTS[value] } },
        statuses: choices(Liability::STATUS_LABELS),
        max_installments: Liability::MAX_INSTALLMENTS,
        entities: records(LegalEntity.actives.ordered),
        third_parties: records(ThirdParty.actives.ordered),
        teams: records(Team.ordered),
        accounts: records(GeneralAccount.actives.in_class(6).ordered, :to_s),
        urls: { index: view.finance_liabilities_path, update: (view.finance_liability_path(liability) if liability.persisted?) }
      }
    end

    private

    def group(entity, liabilities)
      # Ce qu'il resterait à payer si la dette valait ce bout de la fourchette.
      left = ->(liability, cents) { [(cents || liability.retained_cents) - liability.paid_cents, 0].max }
      {
        id: entity.id, name: entity.name, remaining_cents: liabilities.sum(&:remaining_cents),
        low_cents: liabilities.sum { |liability| left.call(liability, liability.low_cents) },
        high_cents: liabilities.sum { |liability| left.call(liability, liability.high_cents) },
        rows: liabilities.map { |liability| row(liability) }
      }
    end

    def row(liability)
      {
        id: liability.id, label: liability.label, kind: { tone: KIND_TONES.fetch(liability.kind, "neutral"), label: liability.kind_label },
        sub: [liability.third_party&.name, liability.team&.name].compact.join(" · ").presence,
        notes: liability.notes.presence&.truncate(NOTE_LENGTH),
        claimed_cents: liability.claimed_cents, ranged: liability.ranged?, low_cents: liability.low_cents, high_cents: liability.high_cents,
        retained_cents: liability.retained_cents, remaining_cents: liability.remaining_cents, paid_cents: liability.paid_cents,
        due: due(liability), url: view.edit_finance_liability_path(liability)
      }
    end

    def due(liability)
      return if liability.expected_on.nil?
      return long_date(liability.expected_on) unless liability.installments > 1

      "#{liability.installments} mensualités, de #{month_name(liability.expected_on)} à #{month_name(liability.last_due_on)}"
    end

    def closed_row(liability)
      closed_on = " le #{long_date(liability.closed_on)}" if liability.closed_on
      { id: liability.id, label: liability.label, sub: "#{liability.legal_entity.name} · #{liability.status_label.downcase}#{closed_on}",
        retained_cents: liability.retained_cents, url: view.edit_finance_liability_path(liability) }
    end
  end
end
