require "net/http"

module Airbnb
  # Le calendrier .ics d'une annonce Airbnb (Calendrier › Disponibilité ›
  # Connecter des calendriers). Lecture seule.
  #
  # Le flux mêle les vraies réservations (« Reserved », avec le lien vers leur
  # page) et les nuits simplement bloquées (« Airbnb (Not available) » : délai de
  # préparation, annonce liée déjà louée…). On ne garde que les premières.
  class Feed
    Event = Struct.new(:external_id, :code, :from_date, :to_date, :url, keyword_init: true)

    class Error < StandardError; end

    # airbnb.com, airbnb.be, fr.airbnb.be, airbnb.co.uk… et rien d'autre : c'est
    # le serveur qui appelle cette adresse.
    HOST = /\A(?:[a-z-]+\.)?airbnb\.(?:[a-z]{2,3}|com?\.[a-z]{2})\z/
    # /calendar/ical/123.ics?s=… ou, depuis fin 2026, /calendar/ical/t/<code>.ics.
    PATH = %r{\A/calendar/ical/(?:[\w-]+/)*[\w-]+\.ics\z}
    DETAILS_URL = %r{https://[^\s\\]+/reservations/details/([A-Z0-9]+)}
    TIMEOUT = 10
    MAX_REDIRECTS = 3

    def self.valid_url?(url) = calendar_uri(url).present?

    def self.calendar_uri(url)
      uri = URI.parse(url.to_s.strip)
      uri if uri.is_a?(URI::HTTPS) && uri.port == 443 && uri.host.to_s.downcase.match?(HOST) && uri.path.match?(PATH)
    rescue URI::InvalidURIError
      nil
    end

    def initialize(url)
      @url = url
    end

    def events
      parse(download(@url))
    end

    private

    def download(url, redirects = MAX_REDIRECTS)
      uri = self.class.calendar_uri(url) or raise Error, "L’adresse ne mène pas à un calendrier Airbnb."
      response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: TIMEOUT, read_timeout: TIMEOUT) do |http|
        http.get(uri.request_uri, "User-Agent" => "Mozilla/5.0 (compatible; iCalendar)", "Accept" => "text/calendar")
      end

      case response
      when Net::HTTPSuccess
        response.body.to_s.dup.force_encoding(Encoding::UTF_8).scrub
      when Net::HTTPRedirection
        raise Error, "Airbnb renvoie sans fin vers une autre adresse." if redirects.zero?

        download(URI.join(uri, response["location"].to_s).to_s, redirects - 1)
      when Net::HTTPNotFound, Net::HTTPForbidden, Net::HTTPGone
        raise Error, "Airbnb ne reconnaît plus ce lien (réponse #{response.code})."
      else
        raise Error, "Airbnb a répondu #{response.code}."
      end
    rescue Timeout::Error
      raise Error, "Airbnb n’a pas répondu à temps."
    rescue SocketError, SystemCallError, OpenSSL::SSL::SSLError, EOFError
      raise Error, "Airbnb est injoignable."
    end

    # Un flux tronqué ferait passer des réservations pour annulées : on exige le
    # calendrier entier.
    def parse(body)
      lines = body.gsub(/\r?\n[ \t]/, "").split(/\r?\n/).map(&:strip).reject(&:empty?)
      unless lines.first == "BEGIN:VCALENDAR" && lines.last == "END:VCALENDAR"
        raise Error, "Airbnb n’a pas renvoyé un calendrier lisible."
      end

      lines.slice_before("BEGIN:VEVENT").drop(1).filter_map { |block| event(block) }
    end

    def event(lines)
      fields = lines.each_with_object({}) do |line, found|
        name, value = line.split(":", 2)
        found[name.split(";").first.upcase] ||= value.to_s
      end
      url, code = fields["DESCRIPTION"].to_s.match(DETAILS_URL)&.then { |match| [match[0], match[1]] }
      return unless url || fields["SUMMARY"].to_s.match?(/\Areserved\b/i)

      from_date = date(fields["DTSTART"])
      to_date = date(fields["DTEND"])
      raise Error, "Une réservation du calendrier Airbnb n’a pas de dates lisibles." unless from_date && to_date

      Event.new(external_id: code || fields["UID"].presence || "#{from_date}/#{to_date}",
                code: code, from_date: from_date, to_date: to_date, url: url)
    end

    def date(value)
      Date.strptime(value.to_s[0, 8], "%Y%m%d")
    rescue Date::Error
      nil
    end
  end
end
