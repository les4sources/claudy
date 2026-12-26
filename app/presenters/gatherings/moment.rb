# frozen_string_literal: true

module Gatherings
  # Quand a lieu un rassemblement, en mots : « Ce jeudi de 9h à 12h », « Jeudi 17
  # décembre de 9h à 12h », « Du 3 au 5 mars ». L'année ne s'écrit que si ce
  # n'est pas celle-ci. Et où il en est : à venir, en cours, terminé.
  class Moment
    def initialize(gathering, now: Time.current)
      @starts = gathering.starts_at
      @ends = gathering.ends_at
      @now = now
    end

    def label
      return "Du #{same_month? ? starts.day : day(starts)} au #{day(ends)}" unless single_day?

      "#{day_name} de #{hour(starts)} à #{hour(ends)}"
    end

    def status
      if now < starts then { kind: "wait", label: "À venir" }
      elsif now <= ends then { kind: "pre", label: "En cours" }
      else { kind: "ok", label: "Terminé" }
      end
    end

    private

    attr_reader :starts, :ends, :now

    def single_day? = starts.to_date == ends.to_date
    def same_month? = starts.strftime("%Y-%m") == ends.strftime("%Y-%m")

    def day_name
      return "Ce #{I18n.l(starts.to_date, format: '%A')}" if starts.to_date == now.to_date
      return "Demain" if starts.to_date == now.to_date + 1

      day(starts, "%A %-d %B").upcase_first
    end

    def day(time, format = "%-d %B")
      I18n.l(time.to_date, format: time.year == now.year ? format : "#{format} %Y")
    end

    def hour(time) = ShortHour.call(time.strftime("%H:%M"))
  end
end
