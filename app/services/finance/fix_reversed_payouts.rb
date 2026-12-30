module Finance
  # Redresse les prélèvements Stripe entrés à l'envers (Michael, 2026-12-30).
  #
  # Quand le solde Stripe passe sous zéro, Stripe prélève la banque. Jusqu'ici la
  # ligne Stripe était toujours écrite en sortie : le compte Stripe s'éloignait de
  # deux fois le montant, et la ligne de banque, sortante elle aussi, n'avait
  # aucun vis-à-vis au 580000.
  #
  # Deux gestes, ensemble ou pas du tout :
  #   1. la ligne Stripe reprend le sens de sa transaction (contre-passée, puis
  #      recomptabilisée à sa date) ;
  #   2. la ligne de banque du même montant, si elle est SEULE à répondre, passe
  #      en virement interne. Sinon on le dit, et quelqu'un tranche.
  class FixReversedPayouts < ServiceBase
    Row = Struct.new(:entry, :bank_entry, :message, keyword_init: true)

    DAYS = MatchStripePayouts::DATE_TOLERANCE

    def initialize(apply: false, whodunnit: nil)
      @apply = apply
      @whodunnit = whodunnit
    end

    def run = catch_error { fix }
    def run! = fix

    private

    def fix
      PaperTrail.request(whodunnit: @whodunnit || "stripe") do
        reversed.map { |entry| fix_entry(entry) }
      end
    end

    # La transaction est positive (l'argent entre chez Stripe), sa ligne non.
    def reversed
      CashEntry.outgoing.where(source_type: "StripeBalanceTransaction",
                               source_id: StripeBalanceTransaction.ledger.where(kind: "payout").where("net_cents > 0"))
               .where.not(status: "excluded").order(:entry_date, :id).to_a
    end

    def fix_entry(entry)
      amount = money(entry.amount_cents.abs)
      reason = blocked(entry)
      return Row.new(entry: entry, message: "#{amount}, laissée telle quelle : #{reason}.") if reason

      candidates = bank_candidates(entry)
      bank = candidates.first if candidates.one?
      write(entry, bank) if @apply

      Row.new(entry: entry, bank_entry: bank,
              message: "#{amount} #{@apply ? 'redressés' : 'à redresser'}, l'argent entre chez Stripe. #{bank_message(bank, candidates)}")
    end

    def write(entry, bank)
      ApplicationRecord.transaction do
        turn_around(entry)
        to_internal_transfer(bank, entry.source.stripe_payout) if bank
      end
    end

    def turn_around(entry)
      Accounting::UnpostCashEntry.new(cash_entry: entry, whodunnit: @whodunnit).run! if entry.posted?
      entry.reload.cash_allocations.each(&:destroy!)
      payout = entry.source.stripe_payout
      entry.reload.update!(amount_cents: entry.amount_cents.abs,
                           label: ["Prélèvement Stripe", payout&.stripe_id].compact.join(" "))
      allocate(entry, payout)
    end

    def to_internal_transfer(bank, payout)
      Accounting::UnpostCashEntry.new(cash_entry: bank, whodunnit: @whodunnit).run! if bank.posted?
      bank.reload.cash_allocations.each(&:destroy!)
      allocate(bank.reload, payout)
    end

    def allocate(entry, payout)
      entry.cash_allocations.create!(general_account: transfer_account, legal_entity: entry.cash_account.legal_entity,
                                     document: payout, amount_cents: entry.amount_cents,
                                     label: ["Prélèvement Stripe", payout&.stripe_id].compact.join(" "))
      Accounting::PostCashEntry.new(cash_entry: entry.reload, whodunnit: @whodunnit).run!
    end

    # Une ligne de banque sortante, du même montant, aux mêmes dates, où Stripe
    # est nommé, et pas déjà reliée à une pièce ou rangée en virement interne.
    def bank_candidates(entry)
      arrival = entry.source.stripe_payout&.arrival_date || entry.value_date || entry.entry_date
      window = ([entry.entry_date, arrival].min - DAYS)..([entry.entry_date, arrival].max + DAYS)

      CashEntry.joins(:cash_account).where(cash_accounts: { kind: "bank", legal_entity_id: entry.cash_account.legal_entity_id })
               .where(amount_cents: entry.amount_cents, entry_date: window).where.not(status: "excluded")
               .matching("stripe").includes(cash_allocations: :general_account)
               .reject { |bank| blocked(bank) || linked?(bank) }
    end

    def linked?(bank)
      bank.cash_allocations.any? { |part| part.document_type.present? || part.general_account.code == GeneralAccount::INTERNAL_TRANSFER_CODE }
    end

    def blocked(entry)
      return "le mois est arrêté" if MonthClosing.closed?(entry.entry_date)

      year = entry.cash_account.legal_entity.fiscal_year_for(entry.entry_date)
      "l'exercice est clôturé" if year.nil? || year.closed?
    end

    def bank_message(bank, candidates)
      if bank
        before = bank.cash_allocations.map { |part| part.general_account.code }.uniq.join(", ").presence || "à affecter"
        "Ligne de banque ##{bank.id} du #{I18n.l(bank.entry_date)} : #{before} → #{GeneralAccount::INTERNAL_TRANSFER_CODE}."
      elsif candidates.any?
        "#{candidates.size} lignes de banque possibles (#{candidates.map { |line| "##{line.id}" }.join(', ')}) : à ranger à la main."
      else
        "Aucune ligne de banque ne lui répond : à chercher à la main."
      end
    end

    def money(cents) = Money.new(cents, "EUR").format

    def transfer_account
      @transfer_account ||= GeneralAccount.find_by!(code: GeneralAccount::INTERNAL_TRANSFER_CODE)
    end
  end
end
