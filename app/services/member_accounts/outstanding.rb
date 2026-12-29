module MemberAccounts
  # « Je ne vois pas à quoi correspond le montant impayé » (Michael, 2026-08-19).
  #
  # Le solde d'un compte est une somme algébrique : consommations en positif,
  # règlements en négatif. Affiché nu, il ne dit rien — 665,08 € peut être un
  # mois oublié comme trois ans de dérive. Ce service refait le lettrage que
  # personne ne tient à la main, et ce qui reste debout EST la réponse.
  #
  # LE LETTRAGE SE FAIT POSTE PAR POSTE (Michael, 2026-09-20). « Quand on fait
  # un paiement de 345 €, c'est pour payer nos charges habitants, pas pour
  # régler d'autres dettes bar ou batchcooking. Sinon on ne s'y retrouve plus. »
  # Un règlement éteint donc les dettes du POSTE qu'il paie, les plus anciennes
  # d'abord — jamais celles d'un autre poste. Avant ça, l'imputation était
  # chronologique tous postes confondus, et un virement de charges partait
  # éponger des bières de juin : le foyer voyait ses charges du mois réclamées
  # alors qu'il venait de les payer.
  #
  # Un excédent sur un poste NE DÉBORDE PAS sur les autres. Il reste une avance
  # sur ce poste. C'est ce qui rend les anomalies visibles : un compte à jour
  # partout sauf 600 € d'avance sur les charges raconte quelque chose qu'un
  # solde global lissé aurait tu.
  #
  # L'imputation est non destructive — rien n'est écrit en base. C'est une
  # LECTURE du grand livre, pas un lettrage comptable : deux personnes qui
  # l'ouvrent voient la même chose, et un règlement encodé demain rebat les
  # cartes sans qu'aucune donnée n'ait à être corrigée.
  #
  # Tout repose sur une condition : que le règlement PORTE le poste qu'il paie,
  # dans son `flow`. `Finance::RecordSettlement` le pose à l'encodage ;
  # l'historique a été repris par `rake finance:backfill_settlement_flows`.
  # Un règlement sans poste identifié tombe dans « Divers », où il n'éteint que
  # du « Divers » — visible, donc réparable.
  #
  # UN RÈGLEMENT QUI NOMME SON MOIS PAIE CE MOIS-LÀ (Michael, 2026-10-05). La
  # reprise a laissé sur chaque paiement de bar le mois qu'il réglait
  # (« reprise-bar:2026-05 »). Imputé au plus ancien, il partait combler un
  # trou d'avril 2024, et la famille Vanhamme voyait mai et juin 2026 réclamés
  # alors qu'elle les avait payés — le vrai trou, lui, restait invisible. Ce
  # règlement éteint donc d'abord les dettes du mois qu'il nomme ; seul son
  # reliquat repart au plus ancien. Le total dû ne bouge pas : c'est la
  # DATATION de ce qui reste dû qui devient juste.
  class Outstanding
    # L'ordre d'affichage. Fixe, pas trié par montant : un tableau dont les
    # lignes changent de place d'un compte à l'autre se relit à chaque fois.
    POSTES = (AccountEntry::FLOWS - ["other"]) + ["other"]
    SANS_POSTE = "other".freeze

    # LA CAGNOTTE SE PAIE AVEC LES CHARGES (Michael, 2026-11-27). Depuis
    # octobre 2026, la cagnotte (10 €) et la balançoire (10 €) sont des lignes
    # à part, mais chaque ménage les verse dans son virement mensuel de
    # charges. Lettrées sur leur propre poste, elles laissaient 20 € « dus » en
    # Cagnotte en face de 20 € « d'avance » en Charges, chaque mois, chez tout
    # le monde. Les deux postes se lettrent donc ensemble ; l'écriture garde son
    # poste et son libellé, seul le lettrage les réunit — et la lecture étant
    # non destructive, ça vaut aussi pour les lignes des décomptes déjà émis.
    LETTRES_ENSEMBLE = { "pot" => "charges" }.freeze

    def self.poste_de(flow)
      flow = flow.presence || SANS_POSTE
      LETTRES_ENSEMBLE.fetch(flow, flow)
    end

    # Une ligne encore due : ce qu'il en reste après imputation des règlements,
    # pas son montant d'origine.
    # `quantity` et `unit_price_cents` viennent de la feuille de bar : « Vin
    # rosé bouteille 40,00 € » se lit comme une bouteille à 40 € tant qu'on ne
    # voit pas que c'en sont cinq à 8 € (Michael, 2026-10-06).
    # `cle` relie une ligne restée due à l'écriture qui l'a portée (son id, ou
    # `:ouverture`) : la frise de l'année en a besoin pour dire, ligne par
    # ligne, ce qui reste du montant facturé.
    # `communication` est celle du virement, quand la ligne est un règlement.
    Ligne = Struct.new(:entry_date, :label, :flow, :amount_cents, :mois_vise, :quantity, :unit_price_cents, :cle,
                       :communication, keyword_init: true) do
      def flow_label = AccountEntry::FLOW_LABELS[flow]
    end

    # « reprise-bar:2026-05 », « reprise-charges:2025-11 » : la référence que
    # la reprise comptable pose sur un règlement mensuel. La forme est stricte
    # exprès — « triodos-2026:SRC-0002:2026-08-11:2 » porte une date de
    # RÉCEPTION, pas le mois réglé, et ne doit rien viser.
    MOIS_VISE = /\Areprise-[a-z-]+:(\d{4})-(\d{2})\z/

    # Un versement pas encore consommé : ce qu'il en reste, et son montant
    # d'origine (« 25 € sur les 75 € versés le 3 novembre »).
    Versement = Struct.new(:ligne, :reste_cents, :verse_cents, keyword_init: true)

    # Un poste et ce qu'il doit encore. `advance_cents` est son contraire : ce
    # qui a été versé au-delà de ce que le poste réclamait.
    Poste = Struct.new(:flow, :amount_cents, :advance_cents, :lignes, keyword_init: true) do
      def label = AccountEntry::FLOW_LABELS.fetch(flow, "Divers")
      def any? = amount_cents.positive?
      def oldest_on = lignes.first&.entry_date

      # Les lignes rangées par mois de leur date, dans l'ordre : le bar se lit
      # mois par mois, comme la feuille de bar qui l'a produit (Michael, 2026-10-19).
      def par_mois = lignes.group_by { |ligne| ligne.entry_date.beginning_of_month }
    end

    def initialize(member_account)
      @account = member_account
    end

    # Ce que doivent PLUSIEURS comptes, poste par poste, en une seule requête
    # groupée : `{ account_id => { "bar" => 12_000, "charges" => -31_000 } }`.
    #
    # Le FIFO d'un poste ne laisse jamais à la fois une dette ouverte et une
    # avance (cf. `imputer`) : ce que le poste doit encore vaut donc son solde
    # net s'il est positif, zéro sinon. D'où `.du`, qui rend le même total que
    # `#total_cents` sans dérouler le lettrage — c'est ce dernier, ligne à ligne
    # et compte par compte, qui avait fait tomber l'écran « À affecter » à
    # l'issue #202.
    def self.nets_par_poste(accounts)
      nets = accounts.to_h { |compte| [compte.id, Hash.new(0)] }
      return nets if nets.empty?

      AccountEntry.where(member_account_id: nets.keys).group(:member_account_id, :flow).sum(:amount_cents)
                  .each { |(id, flow), cents| nets[id][poste_de(flow)] += cents }
      # Le solde d'ouverture entre dans « Divers », comme dans `ouverture`.
      accounts.each { |compte| nets[compte.id][SANS_POSTE] += compte.opening_balance_cents }
      nets
    end

    # Le total encore dû d'après les soldes nets de `nets_par_poste` : une avance
    # sur un poste n'éteint PAS la dette d'un autre.
    def self.du(nets_d_un_compte)
      nets_d_un_compte.values.sum { |cents| [cents, 0].max }
    end

    # Les postes encore dus, dans l'ordre canonique. Un poste soldé n'y est pas.
    def postes
      calcul[:postes]
    end

    # Les postes en avance — un règlement encaissé au-delà de ce que le poste
    # réclamait. Rare, et c'est justement ce qui fait qu'on ne le voit jamais.
    def avances
      calcul[:avances]
    end

    # D'où vient chaque avance : `{ "charges" => [Versement, …] }`, du plus ancien
    # au plus récent. Un solde « en sa faveur » nu ne dit rien (Michael,
    # 2026-12-29) ; la somme des versements d'un poste vaut son avance.
    def versements_en_avance
      calcul[:versements]
    end

    # Ce qui reste à payer, tous postes confondus.
    def total_cents
      calcul[:total_cents]
    end

    def advance_cents
      calcul[:advance_cents]
    end

    def any?
      total_cents.positive?
    end

    # Le mois de la plus ancienne dette encore ouverte, tous postes confondus.
    def oldest_month
      postes.filter_map(&:oldest_on).min&.beginning_of_month
    end

    # Le détail d'UN poste, pour la fenêtre qui s'ouvre au clic sur son montant.
    def poste(flow)
      postes.find { |p| p.flow == flow }
    end

    # Tout ce qui a été facturé au compte (les mouvements positifs), dans
    # l'ordre du grand livre, avec leur montant d'origine.
    def lignes_facturees
      mouvements.select { |ligne| ligne.amount_cents.positive? }
    end

    # Ce qui reste dû de chaque ligne facturée, par `cle`, après lettrage. Une
    # ligne absente de ce hash est entièrement éteinte. C'est le MÊME lettrage
    # que celui du bloc « À régler » : la frise ne peut pas dire autre chose.
    def restes_par_ligne
      postes.flat_map(&:lignes).each_with_object(Hash.new(0)) { |ligne, restes| restes[ligne.cle] += ligne.amount_cents }
    end

    private

    def calcul
      @calcul ||= begin
        ouverts = Hash.new { |hash, key| hash[key] = [] }
        versements = mouvements.group_by { |ligne| self.class.poste_de(ligne.flow) }
                               .to_h { |poste, lignes| [poste, imputer(lignes, ouverts[poste])] }
                               .reject { |_, restants| restants.empty? }
        reserves = Hash.new(0).merge(versements.transform_values { |restants| restants.sum(&:reste_cents) })

        { postes: assembler(ouverts, reserves),
          avances: reserves.to_h,
          versements: versements,
          total_cents: ouverts.values.sum { |lignes| lignes.sum(&:amount_cents) },
          advance_cents: reserves.values.sum }
      end
    end

    # Le FIFO d'un seul poste : chaque règlement éteint les dettes les plus
    # anciennes du poste, et ce qui ne trouve rien à éteindre devient une avance
    # sur ce poste — pas sur le compte. Rend les versements non consommés : une
    # dette qui arrive entame d'abord le plus ancien.
    def imputer(lignes, ouverts)
      reserve = []

      lignes.each do |mouvement|
        if mouvement.amount_cents.positive?
          reste = entamer(reserve, mouvement.amount_cents)
          ouverts << mouvement.dup.tap { |m| m.amount_cents = reste } if reste.positive?
        else
          reste = eteindre(ouverts, -mouvement.amount_cents, mouvement.mois_vise)
          reserve << Versement.new(ligne: mouvement, reste_cents: reste, verse_cents: -mouvement.amount_cents) if reste.positive?
        end
      end

      reserve
    end

    # Paie une dette avec les versements en réserve ; rend ce qu'il en reste dû.
    def entamer(reserve, montant)
      while montant.positive? && reserve.any?
        impute = [reserve.first.reste_cents, montant].min
        reserve.first.reste_cents -= impute
        montant -= impute
        reserve.shift if reserve.first.reste_cents.zero?
      end
      montant
    end

    # Impute un règlement sur les dettes ouvertes du poste — celles du mois
    # qu'il nomme d'abord, s'il en nomme un, puis les plus anciennes ; rend ce
    # qui n'a rien trouvé à éteindre.
    def eteindre(ouverts, montant, mois_vise = nil)
      cibles = mois_vise ? ouverts.partition { |ligne| ligne.entry_date.beginning_of_month == mois_vise }.flatten : ouverts
      cibles.each do |ligne|
        break if montant.zero?

        impute = [ligne.amount_cents, montant].min
        ligne.amount_cents -= impute
        montant -= impute
      end
      ouverts.reject! { |ligne| ligne.amount_cents.zero? }
      montant
    end

    def assembler(ouverts, reserves)
      POSTES.filter_map do |flow|
        lignes = ouverts[flow]
        next if lignes.empty?

        Poste.new(flow: flow, amount_cents: lignes.sum(&:amount_cents),
                  advance_cents: reserves[flow], lignes: lignes.sort_by(&:entry_date))
      end
    end

    def mouvements
      @mouvements ||= [ouverture, *ecritures].compact
    end

    # Le solde d'ouverture est une dette comme une autre : il entre dans la file
    # à sa date, sinon un compte repris avec un arriéré afficherait un total
    # inférieur à son solde. Faute de poste, il tombe dans « Divers ».
    def ouverture
      return nil unless @account.opening_balance_cents != 0

      Ligne.new(entry_date: @account.opening_balance_on || @account.created_at.to_date,
                label: "Solde repris à l'ouverture du compte",
                flow: nil,
                amount_cents: @account.opening_balance_cents,
                cle: :ouverture)
    end

    def mois_vise(entry)
      return nil unless entry.amount_cents.negative?

      annee, mois = entry.account_settlement&.reference.to_s.match(MOIS_VISE)&.captures
      annee && Date.new(annee.to_i, mois.to_i, 1)
    rescue Date::Error
      nil
    end

    def ecritures
      @account.account_entries.chronological.includes(:account_settlement).map do |entry|
        Ligne.new(entry_date: entry.entry_date, label: entry.label.presence || entry.flow_label,
                  flow: entry.flow, amount_cents: entry.amount_cents, mois_vise: mois_vise(entry),
                  quantity: entry.quantity, unit_price_cents: entry.unit_price_cents, cle: entry.id,
                  communication: entry.account_settlement&.reference.presence)
      end
    end
  end
end
