module MemberAccounts
  # La frise de l'année d'un compte (Michael, 2026-12-06) : une case par poste
  # et par mois, verte quand le mois est réglé, orange quand il l'est en
  # partie, rouge quand il attend encore. « 337,32 € de bar » devient « cinq
  # mois de bar non réglés ».
  #
  # Rien n'est recalculé ici : ce qui reste dû vient de `Outstanding`, le même
  # lettrage que le bloc « À régler » juste en dessous. Un mois est donc vert
  # quand le lettrage l'a éteint, même par un virement arrivé plus tard
  # (choix de Michael, 2026-12-06) : la frise ne peut pas dire une autre vérité
  # que le total affiché à côté.
  #
  # Trois règles tranchées le même jour :
  # - le mois en cours reste neutre tant qu'il n'est pas clos (d'autres lignes
  #   peuvent arriver, personne n'est en retard) ;
  # - quelques centimes restants comptent comme réglés (la reprise a laissé
  #   des écarts de 0,01 €) ;
  # - la frise se montre même quand le compte est à jour.
  class YearStrip
    TOLERANCE_CENTS = 10

    ETATS = {
      regle:      "Réglé",
      partiel:    "Réglé en partie",
      en_attente: "En attente",
      en_cours:   "Mois en cours",
      avance:     "Payé d'avance",
      rien:       "Rien de facturé",
      a_venir:    "Pas encore facturé"
    }.freeze

    Case = Struct.new(:flow, :mois, :etat, :facture_cents, :reste_cents, :avance_cents, keyword_init: true) do
      def regle_cents = facture_cents - reste_cents
      def etat_label = ETATS.fetch(etat)
      # Une case vide ou à venir n'a rien à montrer derrière un clic.
      def detail? = facture_cents.positive?
    end

    Rang = Struct.new(:flow, :cases, keyword_init: true) do
      def label = AccountEntry::FLOW_LABELS.fetch(flow, "Divers")
    end

    attr_reader :annee

    def initialize(member_account, annee: nil, today: Date.current, outstanding: nil)
      @account = member_account
      @today = today
      @outstanding = outstanding || Outstanding.new(member_account)
      @annee = annees.include?(annee.to_i) ? annee.to_i : annees.last
    end

    def mois
      @mois ||= (1..12).map { |numero| Date.new(annee, numero, 1) }
    end

    def mois_en_cours = @today.beginning_of_month

    # Les années qu'on peut feuilleter : de la première ligne facturée à
    # aujourd'hui (ou plus tard si une charge est déjà posée sur l'an prochain).
    def annees
      @annees ||= begin
        dates = lignes.map(&:entry_date)
        premiere = [dates.min&.year, @today.year].compact.min
        derniere = [dates.max&.year, @today.year].compact.max
        (premiere..derniere).to_a
      end
    end

    def annee_precedente = annees.include?(annee - 1) ? annee - 1 : nil
    def annee_suivante = annees.include?(annee + 1) ? annee + 1 : nil

    # Un rang par poste qui a quelque chose à montrer cette année, dans
    # l'ordre fixe des postes.
    def rangs
      @rangs ||= Outstanding::POSTES.filter_map do |flow|
        cases = mois.map { |debut| case_de(flow, debut) }
        next if cases.none? { |c| c.facture_cents.positive? || c.etat == :avance }

        Rang.new(flow: flow, cases: cases)
      end
    end

    def any? = rangs.any?

    # Les lignes facturées d'un poste pour un mois, avec ce qu'il en reste :
    # le détail qui s'ouvre au clic sur une case.
    def lignes_du_mois(flow, debut)
      facturees(flow, debut).map { |ligne| [ligne, restes[ligne.cle].clamp(0, ligne.amount_cents)] }
    end

    def case_de(flow, debut)
      du_mois = facturees(flow, debut)
      facture = du_mois.sum(&:amount_cents)
      reste = du_mois.sum { |ligne| restes[ligne.cle].clamp(0, ligne.amount_cents) }
      avance = avances_placees[[flow, debut]].to_i

      Case.new(flow: flow, mois: debut, facture_cents: facture, reste_cents: reste, avance_cents: avance,
               etat: etat(debut, facture, reste, avance))
    end

    private

    def etat(debut, facture, reste, avance)
      if facture.zero?
        return :avance if avance.positive?

        debut >= mois_en_cours ? :a_venir : :rien
      elsif reste <= TOLERANCE_CENTS
        :regle
      elsif debut >= mois_en_cours
        :en_cours
      elsif reste >= facture - TOLERANCE_CENTS
        :en_attente
      else
        :partiel
      end
    end

    def lignes
      @lignes ||= @outstanding.lignes_facturees
    end

    def restes
      @restes ||= @outstanding.restes_par_ligne
    end

    def facturees(flow, debut)
      @par_case ||= lignes.group_by { |ligne| [Outstanding.poste_de(ligne.flow), ligne.entry_date.beginning_of_month] }
      @par_case.fetch([flow, debut], [])
    end

    # Une avance paie ce qui n'est pas encore posé : le mois qui suit la
    # dernière ligne facturée du poste. Michael paie le 30 ses charges du mois
    # suivant ; c'est là qu'elles apparaissent, en pointillé.
    def avances_placees
      @avances_placees ||= @outstanding.avances.each_with_object({}) do |(flow, cents), placees|
        derniere = lignes.select { |ligne| Outstanding.poste_de(ligne.flow) == flow }.map(&:entry_date).max
        placees[[flow, (derniere || @today).beginning_of_month.next_month]] = cents
      end
    end
  end
end
