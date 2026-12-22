module Accounting
  # Passe une opération diverse (Michael, 2026-12-22) : des lignes libres,
  # équilibrées, au journal « Opérations diverses » d'une entité.
  #
  # Tout se vérifie AVANT d'écrire, et chaque refus dit quoi corriger, champ par
  # champ (`Refused#errors`, clés de formulaire : `entry_date`, `lines.2.account_id`…).
  # L'écriture elle-même passe par `PostDocument`, le seul chemin vers le grand
  # livre : numérotation sous verrou, exercice ouvert, équilibre contrôlé une
  # seconde fois par le modèle.
  #
  # Les comptes de trésorerie reliés à une banque, une caisse ou Stripe sont
  # refusés : leurs mouvements viennent des relevés. Une OD sur le 550000
  # ferait mentir la trésorerie face à l'extrait, sans qu'aucune ligne de banque
  # ne l'explique. Le 580000 (virements internes) et les autres comptes 5 sans
  # support restent ouverts. Les comptes d'affectation du résultat (69, 79)
  # aussi sont refusés : c'est la clôture (`CloseFiscalYear`) qui les passe, et
  # les lectures de résultat les ignorent.
  class PostManualEntry
    class Refused < StandardError
      attr_reader :errors

      def initialize(errors)
        @errors = errors
        super(errors.values.first)
      end
    end

    # `lines` : [{ account_id:, debit_cents:, credit_cents:, third_party_id:, team_id:, label: }]
    def initialize(legal_entity:, entry_date:, label:, reason:, lines:, user: nil, piece: nil, extourne_of: nil, whodunnit: nil)
      @entity = legal_entity
      @entry_date = entry_date
      @label = label.to_s.strip
      @reason = reason.to_s.strip
      @lines = Array(lines).map { |line| line.to_h.symbolize_keys }
      @user = user
      @piece = piece
      @extourne_of = extourne_of
      @whodunnit = whodunnit
    end

    def run!
      errors = check
      raise Refused, errors if errors.any?

      ApplicationRecord.transaction do
        entry = ManualEntry.create!(legal_entity: @entity, entry_date: @entry_date, label: @label, reason: @reason,
                                    user: @user, extourne_of: @extourne_of)
        entry.piece.attach(@piece) if @piece.present?
        PostDocument.new(legal_entity: @entity, journal: ManualEntry::JOURNAL, entry_date: @entry_date, label: @label,
                         lines: posted_lines, source: entry, whodunnit: whodunnit).run!
        entry
      end
    end

    # Les avertissements de l'aperçu : rien n'est refusé, mais il faut le savoir.
    def self.warnings(entry_date)
      return [] if entry_date.blank? || !MonthClosing.closed?(entry_date)

      ["#{I18n.l(entry_date, format: '%B %Y').capitalize} est déjà arrêté : l'opération en change les chiffres."]
    end

    private

    # Le connecteur Claude signe lui-même (`claude:<e-mail> — <motif>`).
    def whodunnit
      @whodunnit || [@user&.email, "OD — #{@reason}"].compact.join(" : ").first(250)
    end

    def check
      errors = {}
      errors["legal_entity_id"] = "Choisis la structure." if @entity.blank?
      errors["label"] = "Donne un libellé." if @label.blank?
      errors["reason"] = "Dis pourquoi tu passes cette opération." if @reason.blank?
      check_date(errors)
      check_lines(errors)
      check_extourne(errors)
      errors
    end

    def check_date(errors)
      if @entry_date.blank?
        errors["entry_date"] = "Donne la date."
        return
      end
      return if @entity.blank?

      year = @entity.fiscal_year_for(@entry_date)
      if year.blank?
        errors["entry_date"] = "Aucun exercice de #{@entity.name} ne couvre le #{I18n.l(@entry_date, format: :long)} : crée-le d'abord."
      elsif year.closed?
        errors["entry_date"] = "L'exercice #{year.label} est clôturé : date l'opération dans un exercice ouvert."
      end
    end

    def check_lines(errors)
      kept = @lines.each_with_index.reject { |line, _| blank_line?(line) }
      if kept.size < 2
        errors["lines"] = "Une opération porte au moins deux lignes."
        return
      end

      kept.each do |line, index|
        account = accounts[line[:account_id].to_i]
        key = "lines.#{index}"
        if account.blank?
          errors["#{key}.account_id"] = "Choisis un compte."
        elsif treasury_account_ids.include?(account.id)
          errors["#{key}.account_id"] = "#{account.code} est un compte de trésorerie : ses mouvements viennent des relevés."
        elsif account.appropriation?
          errors["#{key}.account_id"] = "#{account.code} sert à l'affectation du résultat : c'est la clôture qui le passe."
        end
        debit = line[:debit_cents].to_i
        credit = line[:credit_cents].to_i
        if debit.negative? || credit.negative?
          errors["#{key}.amount"] = "Un montant se tape sans signe : choisis la colonne."
        elsif debit.positive? == credit.positive?
          errors["#{key}.amount"] = "Une ligne porte un débit ou un crédit, jamais les deux ni aucun."
        end
        errors["#{key}.third_party_id"] = "Ce tiers n'existe plus." if line[:third_party_id].present? && !ThirdParty.exists?(line[:third_party_id])
        errors["#{key}.team_id"] = "Ce pôle n'existe plus." if line[:team_id].present? && !Team.exists?(line[:team_id])
      end
      return if errors.keys.any? { |k| k.start_with?("lines.") }

      debits = kept.sum { |line, _| line[:debit_cents].to_i }
      credits = kept.sum { |line, _| line[:credit_cents].to_i }
      return if debits == credits

      errors["lines"] = "L'opération n'est pas équilibrée : #{euros(debits)} au débit, #{euros(credits)} au crédit."
    end

    def check_extourne(errors)
      return if @extourne_of.blank?
      return unless ManualEntry.exists?(extourne_of_id: @extourne_of.id)

      errors["base"] = "Cette écriture est déjà extournée."
    end

    def blank_line?(line)
      line[:account_id].blank? && line[:debit_cents].to_i.zero? && line[:credit_cents].to_i.zero?
    end

    def posted_lines
      @lines.reject { |line| blank_line?(line) }.map do |line|
        { account: accounts.fetch(line[:account_id].to_i),
          debit_cents: line[:debit_cents].to_i, credit_cents: line[:credit_cents].to_i,
          third_party: (ThirdParty.find(line[:third_party_id]) if line[:third_party_id].present?),
          team: (Team.find(line[:team_id]) if line[:team_id].present?),
          label: line[:label].to_s.strip.presence }
      end
    end

    def accounts
      @accounts ||= GeneralAccount.actives.where(id: @lines.map { |line| line[:account_id] }.compact_blank).index_by(&:id)
    end

    def treasury_account_ids = @treasury_account_ids ||= self.class.treasury_account_ids

    def self.treasury_account_ids = CashAccount.distinct.pluck(:general_account_id)

    def euros(cents) = ActiveSupport::NumberHelper.number_to_currency(cents / 100.0, unit: "€", format: "%n %u", separator: ",", delimiter: " ")
  end
end
