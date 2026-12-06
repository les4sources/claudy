module Finance
  # Range le loyer d'un habitant dans son propre poste « Loyer » (Michael,
  # 2026-12-06), au lieu de « Charges » où il vivait jusqu'ici.
  #
  # Ce qui bouge, à partir de `since` (1er janvier 2026 par défaut) :
  # - la règle récurrente dont le libellé parle de loyer (« Loyer de la
  #   Glycine ») : les mois suivants naîtront directement en Loyer ;
  # - chaque ligne DUE dont le libellé commence par « Loyer » ;
  # - chaque RÈGLEMENT dont la référence ou les notes parlent de loyer, à
  #   condition qu'il ne porte qu'une écriture (un virement ventilé sur
  #   plusieurs postes ne se devine pas).
  #
  # Pourquoi une date de départ : avant 2026, la reprise a posé UN règlement
  # par mois pour charges et loyer ensemble (« reprise-charges:2025-11 »,
  # 410 €). Le scinder serait inventer ; on laisse donc ces mois soldés dans
  # « Charges », où ils s'équilibrent déjà.
  #
  # Rien ne change de montant : seul le poste bouge. Une ligne libre change de
  # poste en place (PaperTrail garde l'ancien). Une ligne VERROUILLÉE par un
  # décompte émis ne se touche pas (`AccountEntry::Locked`) : on la reclasse
  # par une paire d'écritures datées du jour, −montant en Charges et +montant
  # en Loyer, qui laisse le solde intact et le décompte émis tel qu'il a été
  # envoyé. Rejouer la tâche ne fait rien de plus (clés d'idempotence).
  class MoveRentToOwnPoste < ServiceBase
    FROM = "charges".freeze
    TO = "rent".freeze
    RENT = /loyer/i

    Report = Struct.new(:rules, :moved, :reclassed, :skipped, keyword_init: true) do
      def any? = rules.any? || moved.any? || reclassed.any?
    end

    def initialize(since: Date.new(2026, 1, 1), dry_run: true, whodunnit: nil)
      @since = since.to_date
      @dry_run = dry_run
      @whodunnit = whodunnit || "poste-loyer"
    end

    def run = catch_error { move }
    def run! = move

    private

    def move
      report = Report.new(rules: [], moved: [], reclassed: [], skipped: [])

      ActiveRecord::Base.transaction do
        PaperTrail.request(whodunnit: @whodunnit) do
          rules.each do |rule|
            report.rules << rule
            rule.update!(flow: TO) unless @dry_run
          end

          entries(report).each do |entry|
            if entry.locked?
              report.reclassed << entry
              reclass!(entry) unless @dry_run
            else
              report.moved << entry
              entry.update!(flow: TO) unless @dry_run
            end
          end
        end
      end

      report
    end

    def rules
      RecurringCharge.where(flow: FROM).select { |rule| rule.label.to_s.match?(RENT) }
    end

    def entries(report)
      candidates = AccountEntry.where(flow: FROM).where(entry_date: @since..)
                               .includes(account_settlement: :account_entries).chronological

      candidates.select do |entry|
        if entry.amount_cents.positive?
          entry.label.to_s.match?(/\A\s*loyer/i)
        else
          rent_settlement?(entry, report)
        end
      end
    end

    def rent_settlement?(entry, report)
      settlement = entry.account_settlement
      return false if settlement.nil?
      return false unless [settlement.reference, settlement.bank_reference, settlement.notes].join(" ").match?(RENT)

      return true if settlement.account_entries.size == 1

      report.skipped << [entry, "règlement ventilé sur plusieurs postes"]
      false
    end

    def reclass!(entry)
      account = entry.member_account
      label = "Reclassement en Loyer — #{entry.label}"
      [[FROM, -entry.amount_cents, "out"], [TO, entry.amount_cents, "in"]].each do |flow, cents, side|
        key = "poste-loyer:#{entry.id}:#{side}"
        next if AccountEntry.unscoped.exists?(idempotency_key: key)

        account.account_entries.create!(
          entry_date: Date.current, posted_at: Time.current, amount_cents: cents, flow: flow,
          kind: entry.kind, source: "poste-loyer", label: label, idempotency_key: key
        )
      end
    end
  end
end
