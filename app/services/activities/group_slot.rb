module Activities
  # Le créneau d'une activité que l'équipe pose elle-même sur un séjour, le jour
  # et l'heure convenus avec le porteur (Michael, 2026-12-30) : personne ne voit
  # de créneau à l'écran. Celui qui commence à cette heure-là est repris ; sinon
  # il s'en crée un pour ce seul groupe (`for_group`), jamais proposé au public
  # et libre de chevaucher ceux du porteur.
  class GroupSlot
    def self.find_or_create!(...) = new(...).find_or_create!

    def initialize(experience:, date:, starts_at:, participants:)
      @experience = experience
      @date = parse_date(date)
      @starts_at = parse_time(starts_at)
      @participants = participants.to_i
    end

    def find_or_create!
      raise ServiceError, "Indique le nombre de participants." unless participants.positive?

      minutes = Experiences::WeekCalendar.parse_time(starts_at)
      slots = experience.experience_availabilities
      existing = slots.where(available_on: date).find { |slot| slot.starts_at_minutes == minutes }
      return existing if existing

      slot = ExperienceAvailability.new(experience: experience, available_on: date, starts_at: starts_at,
                                        max_participants: participants, for_group: true)
      return slot if slot.save

      raise ServiceError, "#{experience.name} : #{slot.errors.map(&:message).to_sentence}."
    end

    private

    attr_reader :experience, :date, :starts_at, :participants

    def parse_date(value)
      value.is_a?(Date) ? value : Date.iso8601(value.to_s)
    rescue Date::Error
      raise ServiceError, "Indique le jour de l'activité."
    end

    # « 10h », « 10h30 », « 10:00 » → « 10:00 ».
    def parse_time(value)
      match = value.to_s.strip.match(/\A(\d{1,2})\s*(?:[h:]\s*(\d{2})?)?\z/i)
      raise ServiceError, "Indique l'heure de début (10h, 10h30)." if match.nil? || match[1].to_i > 23 || match[2].to_i > 59

      format("%02d:%02d", match[1].to_i, match[2].to_i)
    end
  end
end
