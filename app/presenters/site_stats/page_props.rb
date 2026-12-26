module SiteStats
  # Reporting › Site web (`site_stats/show`) : les chiffres de la période, le
  # trafic jour par jour et les classements de `SiteStats::Report`.
  class PageProps
    SITE = "https://www.les4sources.be".freeze

    def initialize(report, view:)
      @report = report
      @view = view
    end

    def to_h
      {
        periods: Report::PERIODS.map { |key, label| { label: label, href: view.site_stats_path(period: key), current: key == report.period } },
        period_label: report.period_label,
        from: I18n.l(report.from, format: :long),
        to: I18n.l(report.to, format: :long),
        figures: figures,
        current_visitors: report.current_visitors,
        days: report.daily.map { |day| day.merge(day: I18n.l(day[:day], format: "%-d %B"), weekday: I18n.l(day[:day], format: "%A")) },
        event_pages: content(report.event_pages),
        experience_pages: content(report.experience_pages),
        rankings: rankings
      }
    end

    private

    attr_reader :report, :view

    def figures
      %i[visits pageviews pages_per_visit bounce_rate requests].index_with do |metric|
        { value: report.public_send(metric).to_f, change: report.change(metric)&.to_i }
      end
    end

    def content(rows)
      rows.map do |row|
        row.slice(:label, :path, :visits, :pageviews, :clicks, :submissions)
           .merge(url: (view.polymorphic_path(row[:record]) if row[:record]), site_url: "#{SITE}#{row[:path]}")
      end
    end

    def rankings
      {
        top_pages: report.top_pages, entry_pages: report.entry_pages, sources: report.sources, campaigns: report.campaigns,
        funnel: report.funnel, requests_by_source: report.requests_by_source, events: report.events,
        reservation_pages: report.reservation_pages, devices: report.devices, countries: report.countries,
        browsers: report.browsers, operating_systems: report.operating_systems, tally_forms: report.tally_forms,
        not_found_pages: report.not_found_pages
      }.transform_values { |rows| rows.map { |row| row_props(row) } }
    end

    # Les décimaux de Ruby (`share`) partent en nombres, pas en chaînes.
    def row_props(row)
      row.key?(:share) ? row.merge(share: row[:share]&.to_f) : row
    end
  end
end
