# La place d'une fiche (`Publishable` : une activité, un événement) sur le site
# les4sources.be, pour `components/site/PublicationCard`. `publish_url` et
# `unpublish_url` ne s'offrent qu'à qui peut publier, `stats` à qui voit les
# statistiques du site.
class PublicationProps
  def initialize(view:, record:, publish_url:, unpublish_url:, stats: true, publishable: true)
    @view = view
    @record = record
    @publish_url = publish_url
    @unpublish_url = unpublish_url
    @stats = stats
    @publishable = publishable
  end

  def to_h
    published = record.published?
    {
      published_on: (long_date(record.published_at) if published),
      path: published ? record.public_path : "#{record.public_path_prefix}/#{record.suggested_slug}",
      url: (record.public_url if published),
      visits: (visits if published),
      stats_url: (view.site_stats_path if published && stats),
      publish_url: (publish_url if publishable && !published),
      unpublish_url: (unpublish_url if publishable && published)
    }
  end

  private

  attr_reader :view, :record, :publish_url, :unpublish_url, :stats, :publishable

  def visits
    summary = SiteStats::PageSummary.new(record.public_path)
    return unless summary.any?

    { recent: summary.recent_visits, days: SiteStats::PageSummary::RECENT_DAYS, total: summary.total_visits,
      since: long_date(summary.tracked_since), clicks: summary.recent_clicks, submissions: summary.recent_submissions }
  end

  def long_date(date) = I18n.l(date.to_date, format: "%-d %B %Y")
end
