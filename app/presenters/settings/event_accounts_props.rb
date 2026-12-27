module Settings
  # La comptabilité d'un événement (epic #245) : ce qui a été encaissé, les frais
  # fixes qui s'en déduisent, puis ce qui revient à chacun. Tout est calculé par
  # `Event` et `Events::ShareCalculation`.
  class EventAccountsProps < BaseProps
    def initialize(view:, event:, current_user:)
      super(view: view)
      @event = event
      @current_user = current_user
    end

    def to_h
      { revenue: revenue, stays: stays, sharing: sharing, costs: costs, settlement: settlement,
        urls: { edit: view.edit_event_path(event), costs: view.event_costs_path(event), settle: (view.event_settlement_path(event) if settles?),
                unallocated: (view.finance_unallocated_cash_entries_path if accounting?), payables: (view.finance_payables_path if accounting?) } }
    end

    private

    attr_reader :event, :current_user

    # L'argent VU sur un compte. Dès qu'il y en a, l'estimation encodée à la
    # main ne compte plus.
    def revenue
      allocations = event.cash_allocations.includes(:general_account, cash_entry: :cash_account).order("cash_entries.entry_date DESC")
      {
        estimate_cents: event.sales_amount_cents,
        total_cents: event.recorded_revenue_cents,
        lines: allocations.map do |allocation|
          { id: allocation.id, date: long_date(allocation.cash_entry.entry_date), label: allocation.label.presence || allocation.cash_entry.label,
            cash_account: allocation.cash_entry.cash_account.name, account: allocation.general_account.to_s, amount_cents: allocation.amount_cents }
        end
      }
    end

    # Les séjours liés par une réservation d'espace. On SIGNALE, on ne rattache
    # jamais d'office : ils ont pu louer la salle pour autre chose.
    def stays
      event.linked_stays.map do |stay|
        { id: stay.id, name: stay.customer&.name.presence || "Séjour ##{stay.id}", url: view.stay_path(stay), paid_cents: stay.amount_paid_cents.to_i }
      end
    end

    def sharing
      { percent: event.effective_organizer_share_percent, own: event.organizer_share_overridden?, team: event.team&.name, possible: event.shareable? }
    end

    def costs
      {
        total_cents: event.fixed_costs_cents,
        lines: event.event_costs.ordered.map do |cost|
          { id: cost.id, label: cost.label, amount_cents: cost.amount_cents, space: cost.kind == "space", url: view.event_cost_path(event, cost) }
        end,
        # Reprises à leur prix enregistré, jamais recalculé.
        bookings: event.space_bookings_not_yet_costed.map do |booking|
          { id: booking.id, name: booking.spaces.map(&:name).uniq.join(", ").presence || "Réservation ##{booking.id}", amount_cents: booking.price_cents.to_i,
            url: view.from_space_booking_event_costs_path(event, space_booking_id: booking.id) }
        end
      }
    end

    # Recalculé à chaque affichage tant que l'événement n'est pas réglé ; ensuite
    # ce sont les chiffres figés du règlement.
    def settlement
      {
        status: settled && (settled.paid? ? { kind: "ok", label: "Réglé et payé" } : { kind: "wait", label: "Réglé, en attente de virement" }),
        revenue_cents: share.revenue_cents, costs_cents: share.costs_cents, base_cents: share.base_cents, percent: share.share_percent,
        organizers_cents: share.organizers_cents, house_cents: share.house_cents, total_cents: share.lines_total_cents,
        lines: share.lines.map do |line|
          { id: line.human.id, person: AvatarProps.for(line.human), weight: line.weight, amount_cents: line.amount_cents, transfer: transfer(line.human) }
        end
      }
    end

    def transfer(human)
      line = settlement_lines[human.id]
      return unless line
      return { kind: "ok", label: "Payé" } if line.payable_settled?
      return { kind: "todo", label: "Partiel, reste #{view.number_to_currency(line.remaining_cents / 100.0)}" } if line.partially_paid?

      { kind: "wait", label: "À virer" }
    end

    def settled = event.event_settlement
    def share = @share ||= settled ? Events::ShareCalculation.for_settlement(settled) : Events::ShareCalculation.new(event)

    def settlement_lines
      @settlement_lines ||= settled ? settled.event_settlement_lines.includes(:cash_allocations).index_by(&:human_id) : {}
    end

    # Le règlement passe une écriture : c'est un geste de Sourcier.
    def settles? = !settled && share.lines.any? && !share.organizers_cents.zero? && current_user.sourcier?
    def accounting? = view.section_readable?(:accounting)
  end
end
