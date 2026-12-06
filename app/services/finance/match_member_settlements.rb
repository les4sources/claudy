module Finance
  # Le rapprochement d'une ligne bancaire ENTRANTE avec le compte courant d'un
  # habitant (issue #349).
  #
  # Le geste inverse existe depuis l'epic #246 (`MatchMemberPayouts`) : payer un
  # cuisinier créditeur depuis une ligne sortante. Il manquait le miroir, et ça
  # se voyait — au 2026-09-19, 2 888 € de virements reçus n'avaient jamais été
  # encodés, dont 75 €/mois versés tous les mois depuis janvier. Les soldes
  # « À régler » affichaient des dettes déjà payées.
  #
  # **Ce service ne crée RIEN** (invariant B4, cf. l'en-tête de
  # `Finance::SuggestAllocations`) : il propose, il motive, un humain clique.
  #
  # Quatre indices, du plus sûr au moins sûr. La communication qui porte le code
  # du compte est une quasi-certitude — c'est la communication qu'on a soi-même
  # donnée à l'habitant. L'IBAN déjà vu sur ce compte vient juste après : il
  # désigne un compte en banque, pas une coïncidence. Le nom est un indice
  # humain, faillible. Le montant exact ne dit rien tout seul — deux ménages
  # peuvent devoir la même somme.
  #
  # SEULS LES COMPTES DÉBITEURS SONT PROPOSÉS. Un compte qui ne doit rien n'a
  # pas de dette en face : y imputer un virement le mettrait en faux crédit. Ça
  # borne du même coup les virements qui n'ont rien à faire au grand livre des
  # membres — épicerie, pain, cagnotte, pension d'animaux : sans charge en face,
  # pas de proposition. Seule exception : des charges payées d'avance par un
  # compte désigné sans doute possible (cf. `a_jour_designes`).
  #
  # « Débiteur » se lit POSTE PAR POSTE, comme le lettrage (Michael,
  # 2026-10-05). Un ménage en avance de 310 € sur ses charges et qui doit 120 €
  # de bar a un solde global créditeur — et c'est pourtant le bar qu'il vient
  # de payer. Lu au solde global, ce virement n'était jamais proposé, et ses
  # notes de bar restaient « non payées » alors qu'elles l'étaient (famille
  # Vanhamme, bar de mai et juin 2026).
  class MatchMemberSettlements
    # `recorded_entry` : le règlement de CETTE ligne, déjà sur le compte alors
    # que la ligne n'est plus affectée. Le geste n'est plus d'encaisser mais de
    # relier — un second règlement compterait le virement deux fois.
    Match = Struct.new(:member_account, :due_cents, :reason, :confidence, :flow, :recorded_entry, keyword_init: true) do
      def flow_label = AccountEntry::FLOW_LABELS.fetch(flow, "Divers")
      def already_recorded? = recorded_entry.present?
      def recorded_cents = recorded_entry&.amount_cents.to_i.abs
    end

    CONFIDENCE_RECORDED = 100

    CONFIDENCE_CODE = 95
    CONFIDENCE_IBAN = 85
    CONFIDENCE_NAME = 70
    CONFIDENCE_AMOUNT = 60

    # Les mots trop courts ou trop communs ne font pas un indice de nom : « de »
    # ou « van » rapprocherait la moitié du village.
    NAME_STOPWORDS = %w[de des du la le les van der den und and mme mr sarl srl asbl].freeze
    MIN_NAME_TOKEN = 3
    EMPTY_SET = Set.new.freeze

    def initialize(accounts: nil)
      @accounts = accounts
    end

    # Les propositions pour une ligne de trésorerie, de la plus sûre à la moins.
    # Un compte n'apparaît qu'UNE fois, avec son meilleur indice : proposer deux
    # fois le même compte à deux confiances différentes n'aide personne à
    # décider.
    def for_entry(entry)
      return [] unless entry.amount_cents.positive?
      return [] if entry.cash_allocations.any?

      deja = already_recorded(entry)
      comptes_relies = deja.map { |match| match.member_account.id }
      candidats = (debtors + a_jour_designes(entry)).reject { |compte, _| comptes_relies.include?(compte.id) }
      deja + candidats.filter_map { |compte, du| match_for(entry, compte, du) }
                      .sort_by { |match| [-match.confidence, match.member_account.name.to_s] }
    end

    # Une passe sur toute une page. Les soldes, les IBAN déjà vus et les noms des
    # ménages sont chargés UNE fois par instance, pas une fois par ligne : c'est
    # le rapprochement ligne à ligne qui avait fait tomber l'écran « À affecter »
    # à l'issue #202.
    def for_entries(entries)
      preload_recorded(entries)
      entries.each_with_object({}) do |entry, hash|
        matches = for_entry(entry)
        hash[entry.id] = matches if matches.any?
      end
    end

    private

    # Le règlement que `RecordMemberSettlement` a écrit pour cette ligne, resté
    # sur le compte quand l'affectation a été retirée. Le compte n'est peut-être
    # plus débiteur — c'est justement ce règlement qui a éteint sa dette —, d'où
    # cette recherche à part, hors des débiteurs.
    def already_recorded(entry)
      recorded_by_entry.fetch(entry.id) { recorded_for([entry]).fetch(entry.id, []) }.map do |settlement|
        compte = settlement.member_account
        Match.new(member_account: compte, due_cents: MemberAccounts::Outstanding.du(nets_for(compte)),
                  reason: "Le règlement de ce virement est déjà sur le compte, mais la ligne n'y est plus reliée",
                  confidence: CONFIDENCE_RECORDED, flow: settlement.flow, recorded_entry: settlement)
      end
    end

    def recorded_by_entry = @recorded_by_entry ||= {}

    def preload_recorded(entries)
      ids = entries.select { |entry| entry.amount_cents.positive? }.map(&:id)
      found = recorded_for(entries.select { |entry| ids.include?(entry.id) })
      ids.each { |id| recorded_by_entry[id] = found.fetch(id, []) }
    end

    KEY_PATTERN = /\Asettlement:cash_entry:(\d+):account:(\d+)\z/

    def recorded_for(entries)
      return {} if entries.empty?

      cles = entries.map { |entry| "settlement:cash_entry:#{entry.id}:account:%" }
      AccountEntry.where(kind: "settlement").where("idempotency_key LIKE ANY (ARRAY[?])", cles)
                  .includes(:member_account).to_a
                  .select { |settlement| settlement.idempotency_key.match?(KEY_PATTERN) }
                  .group_by { |settlement| settlement.idempotency_key[KEY_PATTERN, 1].to_i }
    end

    # Les soldes par poste d'un compte qui n'est pas forcément dans la page.
    def nets_for(compte)
      nets.fetch(compte.id) { MemberAccounts::Outstanding.nets_par_poste([compte]).fetch(compte.id, {}) }
    end

    def match_for(entry, compte, du)
      if code_cite?(entry, compte)
        build(entry, compte, du, "La communication porte le code du compte (#{compte.code})", CONFIDENCE_CODE)
      elsif iban_connu?(entry, compte)
        build(entry, compte, du, "Cet IBAN a déjà servi à régler ce compte", CONFIDENCE_IBAN)
      elsif (nom = nom_reconnu(entry, compte))
        build(entry, compte, du, "Le nom de la contrepartie ressemble à #{nom}", CONFIDENCE_NAME)
      elsif du == entry.amount_cents
        build(entry, compte, du, "#{compte.name} doit exactement ce montant", CONFIDENCE_AMOUNT)
      end
    end

    def build(entry, compte, du, reason, confidence)
      Match.new(member_account: compte, due_cents: du, reason: reason, confidence: confidence,
                flow: poste_probable(entry, compte))
    end

    # Le POSTE que ce virement éteint le plus probablement. Ce n'est qu'une
    # présélection : depuis le lettrage par poste, c'est le choix du poste qui
    # fait la valeur du rapprochement, et il revient à un humain. On le lit
    # d'abord dans la communication — « Bar avril », « Charges juin » sont ce que
    # les habitants écrivent — puis, à défaut, on propose le poste le plus
    # ancien encore ouvert, celui qu'un virement vient le plus souvent solder.
    POSTES_PAR_MOTIF = [
      [/poulet|épicerie|epicerie/i, "grocery"],
      [/\bbar\b/i, "bar"],
      [/batch ?cooking|repas/i, "meal"],
      [/d[oô]me/i, "dome"],
      # Le loyer a son propre poste (Michael, 2026-12-06) : « Loyer » passe
      # avant « charges », sinon le virement de loyer retombait dans les frais.
      [/loyer/i, "rent"],
      # La cagnotte se lettre avec les charges (`Outstanding::LETTRES_ENSEMBLE`).
      [/frais|charges|participation|cagnotte/i, "charges"]
    ].freeze

    def poste_probable(entry, compte)
      motif = POSTES_PAR_MOTIF.find { |regex, _| entry.communication.to_s.match?(regex) }
      return motif.last if motif

      poste_le_plus_lourd(compte)
    end

    # À défaut de motif dans la communication, le poste qui doit le plus. Il se
    # lit dans les soldes par poste déjà chargés pour toute la page : passer par
    # `MemberAccounts::Outstanding#postes` donnerait un lettrage complet par
    # compte et par ligne, ce qui est précisément ce qui avait fait tomber cet
    # écran à l'issue #202. C'est une présélection, pas une vérité — l'humain
    # tranche.
    def poste_le_plus_lourd(compte)
      flow, cents = nets.fetch(compte.id, {}).max_by { |_, montant| montant }
      cents.to_i.positive? ? flow : "other"
    end

    # La communication est saisie par l'habitant : elle arrive avec des espaces,
    # des tirets et une casse imprévisible. On compare sur la forme nue.
    def code_cite?(entry, compte)
      haystack = squeezed(entry.communication)
      return false if haystack.blank?

      haystack.include?(squeezed(compte.code))
    end

    def iban_connu?(entry, compte)
      iban = squeezed(entry.counterparty_iban)
      return false if iban.blank?

      known_ibans.fetch(compte.id, EMPTY_SET).include?(iban)
    end

    # Le nom du compte, ou celui d'un membre du ménage : un virement d'un ménage
    # part presque toujours du compte d'une seule des personnes qui y vivent.
    def nom_reconnu(entry, compte)
      contrepartie = normalized(entry.counterparty_name)
      return nil if contrepartie.blank?

      candidate_names(compte).find do |nom|
        tokens(nom).any? { |token| contrepartie.include?(token) }
      end
    end

    def candidate_names(compte)
      [compte.name, *household_names.fetch(compte.household_id, [])].compact_blank.uniq
    end

    # Les comptes DÉBITEURS et ce qu'ils doivent, poste par poste, en une seule
    # requête groupée. Sans ça, calculer la dette de chaque compte pour chaque
    # ligne de la page ferait exploser le nombre de requêtes.
    def debtors
      @debtors ||= comptes.filter_map do |compte|
        du = MemberAccounts::Outstanding.du(nets.fetch(compte.id, {}))
        [compte, du] if du.positive?
      end
    end

    # LES CHARGES SE PAIENT D'AVANCE (Michael, 2026-11-27). Le 30 pour le mois
    # qui vient, ou le 11 alors que Claudy ne pose la charge que le 30 : à cet
    # instant le ménage peut ne rien devoir. Lu aux seuls débiteurs, son
    # virement n'était jamais proposé. Un compte à jour revient donc, mais
    # seulement s'il est désigné sans doute possible : son code dans la
    # communication, ou un IBAN déjà rapproché ET une communication qui parle
    # de charges. Jamais sur un nom ou un montant, et jamais pour un virement
    # d'épicerie ou de pain parti du même compte en banque : sans dette en
    # face, rien d'autre ne distingue des charges payées d'avance d'un achat.
    # Le loyer se paie d'avance comme les charges : il ouvre la même exception.
    CHARGES_MOTIF = Regexp.union(POSTES_PAR_MOTIF.to_h.invert.values_at("charges", "rent"))

    def a_jour_designes(entry)
      a_jour.select do |compte, _|
        code_cite?(entry, compte) || (iban_connu?(entry, compte) && entry.communication.to_s.match?(CHARGES_MOTIF))
      end
    end

    def a_jour
      @a_jour ||= begin
        ids = debtors.to_set { |compte, _| compte.id }
        comptes.reject { |compte| ids.include?(compte.id) }.map { |compte| [compte, 0] }
      end
    end

    def comptes = @comptes ||= (@accounts || MemberAccount.actives.ordered).to_a

    def nets = @nets ||= MemberAccounts::Outstanding.nets_par_poste(comptes)

    # Les IBAN déjà rapprochés sur chaque compte, par la trace que laisse
    # `RecordMemberSettlement` : une `CashAllocation` dont le document est le
    # compte. C'est la mémoire du dispositif — le deuxième virement d'un habitant
    # se reconnaît tout seul.
    def known_ibans
      @known_ibans ||= CashAllocation
                       .where(document_type: "MemberAccount", document_id: comptes.map(&:id))
                       .joins(:cash_entry)
                       .where.not(cash_entries: { counterparty_iban: [nil, ""] })
                       .pluck(:document_id, Arel.sql("cash_entries.counterparty_iban"))
                       .each_with_object({}) do |(account_id, iban), hash|
                         (hash[account_id] ||= Set.new) << squeezed(iban)
                       end
    end

    # Les noms des membres des ménages concernés, chargés d'un coup.
    def household_names
      return @household_names if defined?(@household_names)

      ids = debtors.filter_map { |compte, _| compte.household_id }
      @household_names =
        if ids.empty?
          {}
        else
          HouseholdMember.where(household_id: ids).pluck(:household_id, :name)
                         .each_with_object({}) { |(id, nom), hash| (hash[id] ||= []) << nom }
        end
    end

    def tokens(nom)
      normalized(nom).split.reject { |mot| mot.length < MIN_NAME_TOKEN || NAME_STOPWORDS.include?(mot) }
    end

    # Sans accents ni ponctuation : « Bénédicte » et « BENEDICTE » sont la même
    # personne, et la banque ne garantit ni l'un ni l'autre.
    def normalized(texte)
      I18n.transliterate(texte.to_s).downcase.gsub(/[^a-z0-9]+/, " ").squish
    end

    def squeezed(texte) = texte.to_s.gsub(/[^A-Za-z0-9]+/, "").upcase
  end
end
