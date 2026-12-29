module Accounting
  # Changer le compte d'une ligne du grand livre, sur place (Michael,
  # 2026-12-29) : vider le 499000 ligne par ligne, sans contre-passer ni
  # repasser chaque pièce.
  #
  # La ligne garde son numéro, son sens, son montant, son tiers et son pôle ;
  # PaperTrail garde l'ancien compte et l'auteur. La pièce qui l'a produite
  # (affectation de banque, ligne de facture ou de note de frais) change de
  # compte avec elle : sinon la fiche dirait autre chose que le grand livre, et
  # une nouvelle passation ramènerait l'ancien compte.
  #
  # Ce qui ne se change pas ici est refusé, avec la marche à suivre : exercice
  # clôturé, mois arrêté, déclaration TVA déposée, ligne lettrée, écriture
  # contre-passée, trésorerie, et les lignes que Claudy calcule (fournisseur,
  # TVA, clôture, amortissements, relevés).
  class ChangeLineAccount
    class Refused < StandardError; end

    # Les pièces dont chaque ligne porte son compte.
    DOCUMENTS = %w[CashEntry PurchaseInvoice SalesInvoice ExpenseReport].freeze
    # Les écritures dont les lignes ont été données telles quelles.
    FREE = ["ManualEntry", "LedgerDocument", nil].freeze
    # Clients, fournisseurs et virements internes : soldés par un rapprochement.
    MATCHED_PREFIXES = %w[40 44 58].freeze
    VAT_PREFIXES = %w[411 451].freeze

    # Les comptes où une ligne peut aller : ni trésorerie (elle vient des
    # relevés), ni affectation du résultat (elle vient de la clôture).
    def self.target_accounts
      GeneralAccount.actives.ordered.where.not(id: PostManualEntry.treasury_account_ids).reject(&:appropriation?)
    end

    def initialize(line:, account: nil, user: nil)
      @line = line
      @account = account
      @user = user
    end

    # Pourquoi cette ligne ne change pas de compte ici, `nil` si elle le peut.
    def refusal
      check_line!
      nil
    rescue Refused => e
      e.message
    end

    def run!
      PaperTrail.request(whodunnit: whodunnit) do
        JournalLine.transaction do
          @line.lock!
          check_line!
          check_account!
          move!
        end
      end
      @line
    end

    private

    def entry = @line.journal_entry
    def from = @line.general_account
    def whodunnit = [@user&.email, "compte changé au grand livre"].compact.join(" : ")

    def move!
      old_name = from.to_s
      # Une pièce comptabilisée est figée par ses validations ; ici son écriture
      # change avec elle, et `check_account!` a gardé les règles sur le compte.
      document_line&.tap { |piece| piece.general_account = @account }&.save!(validate: false)
      @line.general_account = @account
      # Une ligne de pièce sans libellé prend le nom de son compte.
      @line.label = @account.to_s if @line.label == old_name
      @line.save!
    end

    def check_account!
      raise Refused, "Choisis un compte." if @account.nil?
      raise Refused, "La ligne est déjà sur ce compte." if @account.id == @line.general_account_id
      raise Refused, "#{@account.code} est désactivé dans le plan comptable." unless @account.active?
      raise Refused, "#{@account.code} est un compte de trésorerie : ses mouvements viennent des relevés." if treasury?(@account)
      raise Refused, "#{@account.code} sert à l'affectation du résultat : c'est la clôture qui le passe." if @account.appropriation?

      case document_line
      when SalesInvoiceLine
        raise Refused, "Une ligne de facture de vente va sur un compte de produit (classe 7)." unless @account.klass == 7
      when ExpenseLine
        raise Refused, "Une ligne de note de frais va sur un compte de charge ou d'investissement (classe 6 ou 2)." unless ExpenseLine::ACCOUNT_CLASSES.include?(@account.klass)
      end
    end

    def check_line!
      check_entry!
      raise Refused, "Cette ligne est la trésorerie de l'écriture : son compte est celui de la banque ou de la caisse." if treasury?(from)
      raise Refused, "Cette ligne est lettrée (#{@line.lettering.code}) : délettre-la d'abord." if @line.lettering
      return if document.nil?

      raise Refused, "Claudy calcule cette ligne (fournisseur, client, TVA ou autre structure) : corrige-la depuis sa pièce." if document_line.nil?

      check_allocation! if document_line.is_a?(CashAllocation)
    end

    def check_entry!
      raise Refused, "L'exercice #{entry.fiscal_year.label} est clôturé : passe une opération diverse dans l'exercice ouvert." if entry.locked?
      if MonthClosing.closed?(entry.entry_date)
        raise Refused, "#{I18n.l(entry.entry_date.beginning_of_month, format: '%B %Y').capitalize} est arrêté : rouvre le mois avant d'y changer un compte."
      end
      raise Refused, "Cette écriture et sa contre-passation s'annulent : il n'y a rien à y changer." if entry.reversal_of_id || JournalEntry.exists?(reversal_of_id: entry.id)
      if VatReturn.exists?(["legal_entity_id = ? AND ? = ANY(journal_entry_ids)", entry.legal_entity_id, entry.id])
        raise Refused, "Cette écriture est dans une déclaration TVA déposée : passe une opération diverse."
      end
      if ManualEntry.exists?(extourne_of_id: entry.id) || (entry.source_type == "ManualEntry" && entry.source&.extourne?)
        raise Refused, "Cette opération et son extourne se répondent : contre-passe-la plutôt que d'en changer un seul côté."
      end
      return if entry.journal != "opening" && (DOCUMENTS + FREE).include?(entry.source_type)

      raise Refused, "Claudy a calculé cette écriture (à-nouveau, relevé, amortissement…) : passe une opération diverse pour la reclasser."
    end

    # Une affectation qui paie une facture (ou un habitant, un versement Stripe)
    # solde son compte : la déplacer laisserait la pièce payée ET ouverte au
    # grand livre.
    def check_allocation!
      if document_line.document_id && from.code.start_with?(*MATCHED_PREFIXES)
        raise Refused, "Cette ligne règle une pièce : change le rapprochement depuis la ligne de trésorerie."
      end
      return unless document_line.document_type == "Event" && document_line.document&.settled?

      raise Refused, "Cet événement est réglé : son partage est figé."
    end

    def treasury?(account) = PostManualEntry.treasury_account_ids.include?(account.id)

    # La pièce dont les lignes portent un compte. Une facture de vente reprise
    # POINTE son écriture au lieu de l'avoir passée.
    def document
      return @document if defined?(@document)

      @document = SalesInvoice.find_by(journal_entry_id: entry.id) || (entry.source if DOCUMENTS.include?(entry.source_type))
    end

    # La ligne de la pièce qui a produit celle-ci : même compte, même pôle, même
    # analytique, même montant. Deux lignes identiques se prennent dans l'ordre.
    def document_line
      return @document_line if defined?(@document_line)

      @document_line = document && find_document_line
    end

    def find_document_line
      candidates = document_lines.select { |candidate| same?(candidate) && posted_cents(candidate).abs == @line.amount_cents }
      twins = entry.journal_lines.sort_by(&:id).select { |other| same?(other) && other.amount_cents == @line.amount_cents }
      named = candidates.select { |candidate| label_of(candidate) == @line.label }
      if named.any?
        candidates = named
        twins = twins.select { |twin| twin.label == @line.label }
      end
      candidates[twins.index { |twin| twin.id == @line.id }]
    end

    def same?(other)
      %i[general_account_id team_id analytic_account_id].all? { |key| other.public_send(key) == @line.public_send(key) }
    end

    def document_lines
      lines = case document
              when CashEntry then document.cash_allocations.where(legal_entity_id: entry.legal_entity_id)
              when PurchaseInvoice then document.purchase_invoice_lines
              when SalesInvoice then document.sales_invoice_lines
              when ExpenseReport then document.expense_lines
              end
      lines.sort_by(&:id)
    end

    # Le montant passé au grand livre : hors TVA quand la TVA a sa propre ligne.
    def posted_cents(candidate)
      return candidate.amount_cents unless candidate.respond_to?(:net_amount_cents) && vat_line?

      candidate.net_amount_cents
    end

    def vat_line? = entry.journal_lines.any? { |other| other.general_account.code.start_with?(*VAT_PREFIXES) }

    def label_of(candidate)
      case candidate
      when CashAllocation then candidate.label.presence || document.label
      when ExpenseLine then [candidate.supplier_name.presence, candidate.label].compact.join(" — ")
      else candidate.display_label
      end
    end
  end
end
