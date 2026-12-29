module Bookkeeping
  module Details
    # Le détail d'une somme : un titre, des lignes dont le total EST la somme,
    # et pour chacune où aller plus loin (`entry_id` : son écriture, `detail` :
    # un détail plus fin, `url` : sa fiche).
    class Base < BaseProps
      # Au-delà, la liste se range d'abord par mois.
      LONG_LIST = 150

      def initialize(params, view:)
        super(view: view)
        @params = params.to_h.symbolize_keys
      end

      def to_h
        { title: title, over: over, note: note, total_cents: rows.sum { |row| row[:cents] }, rows: rows, link: link }
      end

      private

      attr_reader :params

      def over = nil
      def note = nil
      def link = nil
      def rows = @rows ||= build_rows

      def row(key:, label:, cents:, date: nil, sub: nil, entry_id: nil, url: nil, detail: nil, minus: false)
        { key: key.to_s, label: label, date_label: date && short_date(date), sub: sub.presence, cents: cents.to_i,
          entry_id: entry_id, url: url, detail: detail, minus: minus }
      end

      def short_date(date) = I18n.l(date.to_date, format: "%d/%m/%Y")

      # Le même détail, resserré.
      def narrower(**changes) = Details.path(view, kind, **params, **changes)
      def kind = KINDS.key(self.class.name.demodulize)

      def ids(name) = params[name].to_s.split(",").map(&:strip).reject(&:blank?)

      def day(name)
        Date.iso8601(params[name].to_s)
      rescue Date::Error
        raise ActiveRecord::RecordNotFound
      end

      # « 2026-03 » : un seul mois d'une longue liste.
      def month
        @month ||= params[:mois].present? ? day_of_month : nil
      end

      def day_of_month
        Date.strptime(params[:mois], "%Y-%m")
      rescue Date::Error
        raise ActiveRecord::RecordNotFound
      end

      def month_range = month.all_month

      # Une ligne par mois. `sums` : { premier jour du mois => centimes }.
      def month_rows(sums)
        sums.compact.sort.map do |first_day, cents|
          first_day = first_day.to_date
          row(key: first_day, label: month_name(first_day).upcase_first, cents: cents, detail: narrower(mois: first_day.strftime("%Y-%m")))
        end
      end

      def period_label(from, to) = "du #{long_date(from)} au #{long_date(to)}"
    end
  end
end
