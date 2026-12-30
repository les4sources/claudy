module Accounting
  # À quoi sert encore chaque compte du plan (demande de Gaëlle, 2026-12-29) :
  # combien d'écritures il porte dans l'année choisie, toutes structures
  # confondues, la date de la dernière, et ce qui l'utilise en dehors du grand
  # livre. C'est ce qu'on regarde avant d'écarter un ancien compte.
  #
  # On compte des ÉCRITURES, pas des lignes : une pièce ventilée en trois lignes
  # sur le même compte compte une fois. L'à-nouveau en est une.
  class ChartUsage
    FILTERS = %w[used unused inactive].freeze
    SORTS = %w[code entries last].freeze

    # Les comptes que Claudy prend lui-même pour passer ses écritures.
    AUTOMATIC_CODES = [
      GeneralAccount::INTERNAL_TRANSFER_CODE, GeneralAccount::INTER_ENTITY_CODE, GeneralAccount::REVENUE_SHARE_CODE,
      GeneralAccount::CASH_DIFFERENCE_CODE, GeneralAccount::TRAVEL_CODE, GeneralAccount::CONTRIBUTOR_FEE_CODE,
      GeneralAccount::RETAINED_EARNINGS_CODE, GeneralAccount::PROFIT_CARRIED_FORWARD_CODE, GeneralAccount::LOSS_CARRIED_FORWARD_CODE,
      PostPurchaseInvoice::SUPPLIER_CODE, PostPurchaseInvoice::VAT_RECOVERABLE_CODE,
      PostSalesInvoice::CUSTOMER_CODE, PostSalesInvoice::VAT_DUE_CODE,
      PostConsignmentReport::GOODS_CODE, PostConsignmentReport::VOLUNTEERING_CODE,
      Finance::VentilateStripePayout::FEE_ACCOUNT_CODE, GiftVoucher::LIABILITY_ACCOUNT_CODE,
      FixedAsset::DEFAULT_EXPENSE_CODE, *ShopSetting::DEFAULT_ACCOUNT_CODES.values
    ].uniq.freeze

    # Jusqu'à fin juin, on travaille encore sur l'année d'avant : ses comptes
    # s'approuvent à ce moment-là. L'année neuve, presque vide, ferait passer
    # tout le plan pour inutilisé.
    def self.default_year(today = Date.current) = today.month <= 6 ? today.year - 1 : today.year

    # Du plus récent au plus ancien, sans trou.
    def self.years(today = Date.current)
      first = [JournalEntry.minimum(:entry_date)&.year, default_year(today)].compact.min
      (first..today.year).to_a.reverse
    end

    attr_reader :year

    def initialize(year:)
      @year = year
    end

    def entries_count(account) = counts.fetch(account.id, 0)
    def last_on(account) = last_dates[account.id]

    def unused?(account) = account.active? && entries_count(account).zero?

    def select(accounts, filter)
      case filter
      when "used"     then accounts.select { |account| entries_count(account).positive? }
      when "unused"   then accounts.select { |account| unused?(account) }
      when "inactive" then accounts.reject(&:active?)
      else accounts
      end
    end

    # À égalité, dans l'ordre du plan. Un compte jamais mouvementé est « le plus
    # ancien ».
    def sort(accounts, key, descending: false)
      return descending ? accounts.sort_by(&:code).reverse : accounts.sort_by(&:code) if key == "code"

      sign = descending ? -1 : 1
      accounts.sort_by { |account| [sign * (key == "last" ? last_on(account)&.jd.to_i : entries_count(account)), account.code] }
    end

    # Ce qui l'utilise encore, en clair : à lire avant de le désactiver.
    def still_used_by(account)
      labels = settings.fetch(account.id, []).dup
      labels << "écritures automatiques de Claudy" if AUTOMATIC_CODES.include?(account.code)
      labels << "écritures après #{year}" if last_on(account) && last_on(account).year > year
      labels
    end

    private

    def lines = JournalLine.joins(:journal_entry)

    def counts
      @counts ||= lines.where(journal_entries: { entry_date: Date.new(year).all_year })
                       .group(:general_account_id).distinct.count(:journal_entry_id)
    end

    def last_dates = @last_dates ||= lines.group(:general_account_id).maximum("journal_entries.entry_date")

    def settings
      @settings ||= {
        "compte de trésorerie" => CashAccount.actives,
        "règle d’affectation" => AllocationRule.actives,
        "motif de caisse" => CashMotif.where(active: true),
        "charge fixe" => RecurringExpense.where(active: true),
        "recettes des séjours" => RevenueMapping.all,
        "service" => Service.all,
        "correspondance Stripe" => StripeCategoryMapping.all
      }.each_with_object(Hash.new { |hash, id| hash[id] = [] }) do |(label, scope), found|
        scope.where.not(general_account_id: nil).distinct.pluck(:general_account_id).each { |id| found[id] << label }
      end
    end
  end
end
