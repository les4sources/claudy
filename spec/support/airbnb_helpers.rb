# Un calendrier .ics tel qu'Airbnb l'exporte.
module AirbnbHelpers
  AIRBNB_ICAL_URL = "https://www.airbnb.com/calendar/ical/123456.ics?s=secret".freeze

  def airbnb_reserved(code, from, to)
    <<~ICS
      BEGIN:VEVENT
      DTSTAMP:20261227T165729Z
      DTSTART;VALUE=DATE:#{from.strftime('%Y%m%d')}
      DTEND;VALUE=DATE:#{to.strftime('%Y%m%d')}
      SUMMARY:Reserved
      UID:1418fb94e984-#{code.downcase}@airbnb.com
      DESCRIPTION:Reservation URL: https://www.airbnb.com/hosting/reservations/de
       tails/#{code}\\nPhone Number (Last 4 Digits): 1234
      END:VEVENT
    ICS
  end

  def airbnb_blocked(from, to)
    <<~ICS
      BEGIN:VEVENT
      DTSTAMP:20261227T165729Z
      DTSTART;VALUE=DATE:#{from.strftime('%Y%m%d')}
      DTEND;VALUE=DATE:#{to.strftime('%Y%m%d')}
      SUMMARY:Airbnb (Not available)
      UID:7f662ec65913-bloque@airbnb.com
      END:VEVENT
    ICS
  end

  def airbnb_calendar(*events)
    ["BEGIN:VCALENDAR\nPRODID:-//Airbnb Inc//Hosting Calendar 1.0//EN\nCALSCALE:GREGORIAN\nVERSION:2.0\n", *events, "END:VCALENDAR\n"]
      .join.gsub("\n", "\r\n")
  end

  def stub_airbnb(*events, url: AIRBNB_ICAL_URL)
    stub_request(:get, url).to_return(status: 200, body: airbnb_calendar(*events))
  end
end

RSpec.configure { |config| config.include AirbnbHelpers }
