module Settings
  # Paramètres › Tarifs : le barème, par domaine, avec l'historique de chaque prix.
  class RateProps < BaseProps
    def to_h
      { groups: Rate.grouped.map { |name, rates| { name: name, rates: rates.map { |rate| row(rate) } } } }
    end

    private

    def row(rate)
      {
        id: rate.id, label: rate.label.presence || rate.key, key: rate.key, url: view.rate_path(rate),
        percent: rate.percent?, amount_cents: rate.amount_cents,
        versions: rate.versions_history.map do |version|
          decorated = version.decorate
          { id: version.id, amount: decorated.amount, period: decorated.period, note: version.note.presence }
        end,
        # Le prix déjà programmé : il se voit sans ouvrir l'historique.
        upcoming: upcoming(rate)
      }
    end

    def upcoming(rate)
      version = rate.versions_history.select { |candidate| candidate.active_from.future? }.min_by(&:active_from)
      version && "#{version.decorate.amount} dès le #{long_date(version.active_from)}"
    end
  end
end
