# frozen_string_literal: true

module Agenda
  # L'agenda des Sourciers, nouvelle interface (Michael, 2026-12-22) : un
  # planning mural de trois mois à partir du mois demandé, une ligne par jour.
  # Trois natures d'information, trois traitements :
  #   - le DÉCOR (congés scolaires, fériés) teinte la date ; ses fiches d'un
  #     jour qui se suivent n'ont qu'une étiquette ;
  #   - les PÉRIODES (plus d'un jour) courent en filet vertical ; celles qui
  #     disent qui est là ou pas (vacances, gardes) restent pâles ;
  #   - les MOMENTS d'un jour sont en couleur pleine.
  # Le CYCLE en cours longe le bord du mois.
  # La nature est celle de la catégorie (`GatheringCategory::KINDS`).
  class GatheringQuarter
    MONTHS = 3

    Period = Struct.new(:gathering, :from, :to, :lane, :quiet, keyword_init: true) do
      def covers?(date) = date.between?(from, to)
    end
    Label = Struct.new(:gathering, :kind, :ends_on, keyword_init: true)
    Day = Struct.new(:date, :cycle, :backdrop, :bars, :labels, keyword_init: true)
    Month = Struct.new(:first, :days, :lanes, keyword_init: true)

    attr_reader :first

    # `gatherings` : décorés ; `cycles` : ceux qui touchent le trimestre.
    def initialize(first:, gatherings:, cycles:)
      @first = first.to_date.beginning_of_month
      @cycles = cycles.sort_by(&:start_date)
      sorted = gatherings.sort_by { |gathering| [gathering.starts_at, gathering.id] }
      backdrops, others = sorted.partition { |gathering| kind(gathering) == "holiday" }
      @backdrops = merge(backdrops)
      multi, @moments = others.partition { |gathering| from(gathering) < to(gathering) }
      @periods = multi.map do |gathering|
        Period.new(gathering: gathering, from: from(gathering), to: to(gathering), quiet: kind(gathering) == "absence")
      end
    end

    def self.range(date)
      first = date.to_date.beginning_of_month
      first..(first >> (MONTHS - 1)).end_of_month
    end

    def last = self.class.range(@first).last

    def months
      @months ||= Array.new(MONTHS) { |offset| build_month(@first >> offset) }
    end

    private

    # Sans catégorie (supprimée depuis), c'est un rassemblement comme un autre.
    def kind(gathering) = gathering.object.gathering_category&.kind || "gathering"
    def from(gathering) = gathering.starts_at.to_date
    def to(gathering) = gathering.ends_at.to_date

    # Des jours de congé qui se suivent (même catégorie) = une seule période.
    def merge(gatherings)
      gatherings.group_by { |gathering| gathering.object.gathering_category_id }.values.flat_map do |list|
        list.each_with_object([]) do |gathering, runs|
          if runs.any? && from(gathering) <= runs.last.to + 1
            runs.last.to = [runs.last.to, to(gathering)].max
          else
            runs << Period.new(gathering: gathering, from: from(gathering), to: to(gathering))
          end
        end
      end
    end

    def build_month(first)
      dates = (first..first.end_of_month)
      periods = @periods.select { |period| period.from <= dates.last && period.to >= dates.first }.map(&:dup)
      lanes = pack(periods)
      Month.new(first: first, lanes: lanes, days: dates.map { |date| build_day(date, periods, lanes) })
    end

    def build_day(date, periods, lanes)
      labels = @backdrops.select { |run| starts_here?(run, date) }.map { |run| Label.new(gathering: run.gathering, kind: :backdrop, ends_on: end_of(run, date)) }
      labels += periods.select { |period| starts_here?(period, date) }.map do |period|
        Label.new(gathering: period.gathering, kind: period.quiet ? :presence : :moment, ends_on: end_of(period, date))
      end
      labels += @moments.select { |gathering| from(gathering) == date }.map { |gathering| Label.new(gathering: gathering, kind: kind(gathering) == "absence" ? :presence : :moment) }
      Day.new(date: date, labels: labels, cycle: @cycles.find { |cycle| date.between?(cycle.start_date, cycle.end_date) }, backdrop: @backdrops.any? { |run| run.covers?(date) },
              bars: Array.new(lanes) { |lane| periods.find { |period| period.lane == lane && period.covers?(date) } })
    end

    # Une période commencée avant redit son nom le premier du mois.
    def starts_here?(period, date)
      period.from == date || (date.day == 1 && period.covers?(date))
    end

    def end_of(period, date) = (period.to if period.to > date)

    def pack(periods)
      ends = []
      periods.sort_by { |period| [period.from, period.to] }.each do |period|
        lane = ends.index { |taken| taken < period.from } || ends.size
        ends[lane] = period.to
        period.lane = lane
      end
      ends.size
    end
  end
end
