require "net/http"

module Plausible
  # Lecture des statistiques de Plausible, auto-hébergé (stats.semisto.org), par
  # l'API de requêtes v2. Sans `PLAUSIBLE_API_KEY`, `configured? == false` et
  # rien ne part.
  class Client
    DEFAULT_BASE_URL = "https://stats.semisto.org".freeze
    DEFAULT_SITE_ID = "les4sources.be".freeze
    OPEN_TIMEOUT = 3
    READ_TIMEOUT = 5

    # Tout échec sort d'ici sous cette forme ; son message s'affiche tel quel.
    class Error < StandardError; end

    def self.base_url = (ENV["PLAUSIBLE_URL"].presence || DEFAULT_BASE_URL).chomp("/")
    # Le site tel que Plausible le nomme (Réglages du site › Domaine).
    def self.site_id = ENV["PLAUSIBLE_SITE_ID"].presence || DEFAULT_SITE_ID
    def self.api_key = ENV["PLAUSIBLE_API_KEY"].presence
    def self.configured? = api_key.present?

    # Le tableau de bord de Plausible, filtré sur une page.
    def self.dashboard_url(path) = "#{base_url}/#{site_id}?period=all&f=is,page,#{path}"

    # Les lignes de résultat : [{ "metrics" => [...], "dimensions" => [...] }].
    def query(metrics:, date_range:, **options)
      raise Error, "Plausible n’est pas encore branché : il manque sa clé d’API." unless self.class.configured?

      body = post({ site_id: self.class.site_id, metrics: metrics, date_range: date_range, **options })
      body.fetch("results")
    rescue JSON::ParserError, KeyError
      raise Error, "Réponse illisible de Plausible."
    rescue Timeout::Error, SocketError, SystemCallError, OpenSSL::SSL::SSLError, EOFError
      raise Error, "Plausible ne répond pas pour l’instant."
    end

    private

    def post(payload)
      uri = URI.parse("#{self.class.base_url}/api/v2/query")
      request = Net::HTTP::Post.new(uri, "Authorization" => "Bearer #{self.class.api_key}", "Content-Type" => "application/json")
      request.body = payload.to_json
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                                                     open_timeout: OPEN_TIMEOUT, read_timeout: READ_TIMEOUT) { |http| http.request(request) }
      case response
      when Net::HTTPSuccess then JSON.parse(response.body)
      when Net::HTTPUnauthorized, Net::HTTPForbidden, Net::HTTPNotFound
        raise Error, "Plausible refuse la clé d’API pour le site #{self.class.site_id}."
      else
        raise Error, "Plausible a répondu #{response.code}."
      end
    end
  end
end
