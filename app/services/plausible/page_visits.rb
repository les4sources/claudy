module Plausible
  # Ce que reçoivent des pages du site : les visiteurs d'une liste de pages, ou
  # le détail d'une seule. Gardé dix minutes ; un échec ne se garde pas.
  class PageVisits
    TTL = 10.minutes
    SOURCES = 5

    def initialize(client: Client.new)
      @client = client
    end

    # { "/evenements/concert" => 42 }, zéro pour une page jamais vue.
    def totals(paths)
      paths = paths.uniq.sort
      return {} if paths.empty?

      cached("totals", paths) do
        rows = client.query(metrics: %w[visitors], date_range: "all", dimensions: %w[event:page], filters: only(paths))
        paths.index_with(0).merge(rows.to_h { |row| [row["dimensions"].first, row["metrics"].first] })
      end
    end

    def detail(path)
      cached("detail", path) do
        visitors, pageviews = metrics(path, "all")
        {
          visitors: visitors, pageviews: pageviews, recent: metrics(path, "30d").first,
          sources: client.query(metrics: %w[visitors], date_range: "all", dimensions: %w[visit:source], filters: only([path]),
                                pagination: { limit: SOURCES })
                         .map { |row| { label: source(row["dimensions"].first), visitors: row["metrics"].first } }
        }
      end
    end

    private

    attr_reader :client

    def metrics(path, date_range)
      client.query(metrics: %w[visitors pageviews], date_range: date_range, filters: only([path])).first&.fetch("metrics") || [0, 0]
    end

    def only(paths) = [["is", "event:page", paths]]

    def source(name) = name == "Direct / None" ? "Accès direct" : name

    def cached(kind, key, &)
      Rails.cache.fetch(["plausible", Client.site_id, kind, Digest::SHA256.hexdigest(key.to_json)], expires_in: TTL, &)
    end
  end
end
