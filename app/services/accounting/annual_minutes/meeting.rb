module Accounting
  module AnnualMinutes
    # La réunion qui approuve les comptes, telle qu'on la décrit au formulaire :
    # quand, où, qui. Rien d'autre n'est demandé, et rien n'est deviné : ce qui
    # se décide en séance reste « à compléter » dans le document.
    class Meeting
      include ActiveModel::Model

      # Vide : on ne sait pas encore, le PV le laisse à compléter.
      ATTENDANCES = { "" => "À confirmer", "present" => "Présent·e", "represented" => "Représenté·e", "excused" => "Excusé·e" }.freeze
      MAX_PEOPLE = 40
      SHORT_TEXTS = %i[started_at place chair secretary seat company_number].freeze

      Person = Struct.new(:name, :attendance, :represented_by, :shares, keyword_init: true) do
        def attendance_label = ATTENDANCES.fetch(attendance, ATTENDANCES[""])
        def known? = attendance.present?
        def counted? = attendance.in?(%w[present represented])
      end

      attr_accessor :fiscal_year, *SHORT_TEXTS
      attr_reader :held_on, :convened_on, :people

      validates :held_on, presence: { message: "Choisis la date de la réunion" }
      validate :held_after_the_year, :convened_before_the_meeting, :someone_attends, :representatives_named
      validate { SHORT_TEXTS.each { |name| errors.add(name, "Ce texte est trop long") if public_send(name).to_s.length > 200 } }

      def initialize(attributes = {})
        @people = []
        super
      end

      def held_on=(value)
        @held_on = date(value)
      end

      def convened_on=(value)
        @convened_on = date(value)
      end

      # Une ligne sans nom n'est pas une personne.
      def people=(list)
        rows = list.respond_to?(:values) ? list.values : Array(list)
        @people = rows.first(MAX_PEOPLE).filter_map do |row|
          row = row.to_h.with_indifferent_access
          name = row[:name].to_s.squish.first(120)
          next if name.blank?

          attendance = ATTENDANCES.key?(row[:attendance].to_s) ? row[:attendance].to_s : ""
          Person.new(name: name, attendance: attendance, shares: row[:shares].to_s[/\d+/]&.to_i,
                     represented_by: (row[:represented_by].to_s.squish.first(120).presence if attendance == "represented"))
        end
      end

      # Jours pleins entre la convocation et la réunion.
      def notice_days
        (held_on - convened_on).to_i if held_on && convened_on
      end

      private

      def date(value)
        value.is_a?(Date) ? value : Date.iso8601(value.to_s)
      rescue Date::Error
        nil
      end

      def held_after_the_year
        errors.add(:held_on, "La réunion se tient après la fin de l’exercice") if held_on && fiscal_year && held_on <= fiscal_year.ends_on
      end

      def convened_before_the_meeting
        errors.add(:convened_on, "La convocation précède la réunion") if notice_days&.negative?
      end

      def someone_attends
        errors.add(:people, "Ajoute au moins une personne") if people.empty?
      end

      def representatives_named
        alone = people.select { |person| person.attendance == "represented" && person.represented_by.blank? }
        errors.add(:people, "Dis par qui #{alone.map(&:name).to_sentence} se fait représenter") if alone.any?
      end
    end
  end
end
