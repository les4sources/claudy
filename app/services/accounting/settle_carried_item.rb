module Accounting
  # Solder un montant reporté avec le mouvement du même montant retrouvé dans
  # l'exercice (`CarriedItems`, demande de Gaëlle, 2026-12-30).
  #
  #   * une ligne de trésorerie à affecter s'affecte en entier au compte du
  #     report, et se comptabilise ;
  #   * une ligne posée ailleurs change de compte sur place (`ChangeLineAccount`,
  #     avec toutes ses gardes) : l'année ne la compte plus une seconde fois.
  #
  # Le choix se revérifie ici, sous verrou : le montant doit être encore ouvert,
  # et le mouvement encore libre.
  class SettleCarriedItem
    class Refused < StandardError; end

    def initialize(fiscal_year:, account_id:, line_id:, cash_entry_id: nil, journal_line_id: nil, user: nil)
      @fiscal_year = fiscal_year
      @account_id = account_id
      @line_id = line_id
      @cash_entry_id = cash_entry_id
      @journal_line_id = journal_line_id
      @user = user
    end

    # Rend la ligne de trésorerie ou d'écriture qui solde le montant.
    def run!
      ApplicationRecord.transaction do
        @fiscal_year.lock!
        raise Refused, "L'exercice #{@fiscal_year.label} est clôturé : plus rien ne s'y solde." if @fiscal_year.closed?

        find_item!
        @cash_entry_id.present? ? allocate! : move!
      end
    rescue ChangeLineAccount::Refused, PostDocument::MissingFiscalYear, ActiveRecord::RecordInvalid => e
      raise Refused, e.message
    end

    private

    def find_item!
      @carried = CarriedItems.new(fiscal_year: @fiscal_year)
      @account = @carried.account(@account_id)
      @item = @account&.open_items&.find { |item| item.line.id == @line_id.to_i }
      raise Refused, "Ce montant n'est plus ouvert : la page a changé depuis." if @item.nil?
      raise Refused, "Ce compte s'extourne : passe une opération diverse." if @account.settled_by == :reversal
      raise Refused, "#{general_account.code} est désactivé dans le plan comptable : réactive-le d'abord." unless general_account.active?
    end

    def general_account = @account.general_account

    def allocate!
      entry = @carried.pending_cash_entries(@item).find_by(id: @cash_entry_id)
      raise Refused, "Cette ligne de trésorerie n'est plus à affecter." if entry.nil?

      PaperTrail.request(whodunnit: whodunnit) do
        entry.with_lock do
          CashAllocation.create!(cash_entry: entry, general_account: general_account, legal_entity: @fiscal_year.legal_entity,
                                 third_party: @item.line.third_party, amount_cents: entry.amount_cents, label: entry.label)
          PostCashEntry.new(cash_entry: entry, whodunnit: whodunnit).run!
        end
      end
      entry
    end

    def move!
      line = @carried.misplaced_lines(@item).find_by(id: @journal_line_id)
      raise Refused, "Cette ligne a changé de compte depuis." if line.nil?

      ChangeLineAccount.new(line: line, account: general_account, user: @user).run!
    end

    def whodunnit = [@user&.email, "montant reporté soldé"].compact.join(" : ")
  end
end
