module Finance
  # Le guide de la comptabilité (Michael, 2026-10-17) : ce qu'il faut à une
  # personne qui DÉMARRE pour oser ouvrir la section.
  #
  # Les écrans sont justes, mais ils parlent le langage de celle qui les a
  # demandés : « affecter », « rapprocher », « contre-passer », « À-nouveau ».
  # Quelqu'un qui arrive ne sait ni par où commencer, ni ce que veut dire le
  # bouton qu'il a sous les yeux. D'où trois choses, toutes tirées d'ici :
  #
  #   * un LEXIQUE en mots simples, une seule fois, pour que la même notion ne
  #     soit pas expliquée de trois façons sur trois écrans ;
  #   * une AIDE PAR ÉCRAN (à quoi il sert, les gestes dans l'ordre, les mots à
  #     connaître), posée par le layout sous le titre de chaque page ;
  #   * la ROUTINE : ce qu'on fait chaque semaine, chaque mois, chaque année.
  #
  # Le texte vit en Ruby et non dans les vues : une spec vérifie que chaque
  # écran de la section a son aide, et que chaque mot cité existe au lexique.
  module Guide
    Term = Data.define(:key, :word, :definition)
    Page = Data.define(:purpose, :steps, :terms)
    # Un geste de la routine : son libellé et la route qui y mène.
    Task = Data.define(:label, :route)

    TERMS = [
      Term.new("a-affecter", "À affecter",
               "L'état d'une ligne de trésorerie dont personne n'a encore dit ce qu'elle est. Le compteur « À affecter » " \
               "doit tomber à zéro chaque mois : tant qu'il ne l'est pas, aucun résultat n'est fiable."),
      Term.new("a-nouveau", "À-nouveau",
               "L'écriture du premier jour d'un exercice, qui reprend les soldes de la fin de l'exercice précédent " \
               "(banque, dettes, prêts…). Sans elle, chaque année repartirait de zéro."),
      Term.new("affecter", "Affecter",
               "Dire à quoi correspond un mouvement d'argent : quel compte du plan comptable (par exemple un achat de " \
               "marchandises), quelle entité et, si possible, quel pôle. Une ligne peut être affectée en plusieurs parts."),
      Term.new("affectation-resultat", "Affectation du résultat",
               "Le geste de la clôture qui verse le bénéfice (ou la perte) de l'année dans le « résultat reporté » " \
               "(compte 14), par les comptes 693 et 793. Après lui, charges et produits de l'année font zéro."),
      Term.new("amortissement", "Amortissement",
               "La part du prix d'un bien durable qu'on compte chaque année comme une charge, sur sa durée " \
               "d'utilisation : un poêle de 5 000 € utilisé 10 ans coûte 500 € par an. L'écriture de l'année s'appelle " \
               "la dotation (compte 630)."),
      Term.new("analytique", "Analytique (pôle)",
               "La deuxième lecture des chiffres : non plus par nature (achats, loyers…) mais par activité (hébergement, " \
               "épicerie, bar…). C'est le pôle qu'on choisit en affectant. Ce qui n'a pas de pôle reste visible comme " \
               "« non affecté »."),
      Term.new("arrete", "Arrêté du mois",
               "Le contrôle de fin de mois. Claudy vérifie que tout est importé, affecté, facturé et envoyé, puis on " \
               "fige le mois. Il se fait au début du mois suivant."),
      Term.new("balance", "Balance",
               "Le tableau de tous les comptes avec leur total au débit, au crédit et leur solde sur une période. Le " \
               "total des débits égale toujours celui des crédits : sinon, quelque chose cloche."),
      Term.new("bilan", "Bilan",
               "La photo de l'entité au dernier jour de l'exercice : ce qu'elle possède (actif : bâtiments, matériel, " \
               "créances, banque) et ce qui le finance (passif : fonds propres, prêts, dettes). Les deux totaux sont " \
               "toujours égaux."),
      Term.new("charge-fixe", "Charge fixe",
               "Une dépense qui revient (abonnement, assurance, emprunt), notée une fois pour que la trésorerie la " \
               "prévoie. Ce n'est pas une dette, c'est une prévision. À ne pas confondre avec les charges récurrentes, " \
               "qui facturent les habitants (section Comptes)."),
      Term.new("coda", "CODA",
               "Le format des relevés bancaires belges. On le télécharge dans la banque en ligne et on le dépose dans " \
               "Claudy : chaque mouvement devient une ligne de trésorerie. Beobank donne un fichier Excel à la place, " \
               "qui se dépose au même endroit."),
      Term.new("comptabiliser", "Comptabiliser",
               "Transformer une ligne entièrement affectée en écriture au grand livre (on dit aussi « passer » " \
               "l'écriture). Avant, tout se corrige ; après, on ne corrige plus qu'en contre-passant."),
      Term.new("cloture", "Clôture d'exercice",
               "Le geste de fin d'année, une fois les comptes arrêtés avec le comptable : Claudy affecte le résultat, " \
               "verrouille les écritures de l'année et pose l'à-nouveau de la suivante."),
      Term.new("compte-resultats", "Compte de résultats",
               "Le film de l'année : ce que l'entité a gagné (produits, classe 7) et dépensé (charges, classe 6), et " \
               "la différence, le résultat."),
      Term.new("compte", "Compte du plan comptable",
               "Un numéro à six chiffres qui range chaque montant par nature. Le premier chiffre donne la famille : " \
               "1 fonds propres et prêts, 2 bâtiments et matériel, 4 tiers (40 clients, 44 fournisseurs), 5 banque et " \
               "caisse, 6 charges (ce qu'on dépense), 7 produits (ce qu'on gagne)."),
      Term.new("compte-courant", "Compte courant d'un habitant",
               "Le compte de chaque ménage ou Sourcier : ce qu'il consomme (bar, charges) et ce qu'il paie. Il se lit " \
               "dans la section Comptes ; en comptabilité, on y rapproche les virements des habitants."),
      Term.new("contre-passer", "Contre-passer",
               "Annuler une écriture en passant l'écriture inverse, du même montant. Une écriture ne s'efface jamais : " \
               "l'erreur et sa correction restent lisibles."),
      Term.new("debit-credit", "Débit et crédit",
               "Les deux colonnes de toute écriture. Pour la banque, un débit est de l'argent qui entre et un crédit de " \
               "l'argent qui sort. Chaque écriture a autant au débit qu'au crédit : c'est la « partie double ». Claudy " \
               "les génère ; tu ne les tapes que dans une opération diverse."),
      Term.new("decompte", "Décompte",
               "Le relevé mensuel du compte courant d'un habitant : ce qu'il doit et ce qu'il a payé. Il s'émet une fois " \
               "le mois terminé (bar et charges posés), puis s'envoie, depuis la section Comptes. Tant qu'il n'est pas " \
               "envoyé, il se régénère ; une ligne arrivée après son envoi passe sur le décompte suivant."),
      Term.new("dette", "Dette ou litige",
               "Une somme que la maison doit, ou risque de devoir, sans facture encodée : une taxe réclamée, un arriéré, " \
               "une contestation. On la note pour que la trésorerie ne paraisse pas meilleure qu'elle n'est."),
      Term.new("echeance", "Échéance",
               "Une date légale à tenir : déclaration de TVA, dépôt des comptes, impôts. Chaque obligation (la règle) " \
               "produit ses échéances (les dates)."),
      Term.new("ecriture", "Écriture",
               "Une ligne datée du grand livre qui dit qu'un montant passe d'un compte à un autre. Elle naît d'un fait " \
               "(ligne de banque, facture, décompte). Seule l'opération diverse se tape à la main, avec son motif."),
      Term.new("entite", "Entité",
               "Une structure juridique qui tient sa propre comptabilité, comme la Fondation ou la SRL. Une dépense de " \
               "l'une payée depuis le compte de l'autre reste une dépense de la première."),
      Term.new("exclure", "Exclure",
               "Sortir de la file une ligne de trésorerie qui n'a rien à y faire (un doublon, par exemple). Elle ne se " \
               "supprime pas : on donne un motif, et la trace reste."),
      Term.new("exercice", "Exercice",
               "L'année comptable d'une entité. Une fois l'exercice clôturé, plus aucune écriture n'y bouge."),
      Term.new("extourne", "Extourne",
               "L'opération inverse d'une régularisation, passée au premier jour de l'exercice suivant. La charge ou le " \
               "produit rattaché à l'année d'avant n'est ainsi pas compté une seconde fois quand la facture ou le " \
               "paiement arrive."),
      Term.new("facture-achat", "Facture d'achat",
               "Une facture reçue d'un fournisseur. Elle passe par « À traiter » (on complète ses lignes), « À valider » " \
               "(le pôle dit oui), « À payer », puis « Payée » quand le virement est rapproché."),
      Term.new("facture-vente", "Facture de vente",
               "Une facture que la maison émet (dans OkiOki). Claudy la garde, la relie à ce qu'elle facture et dit si " \
               "elle est payée."),
      Term.new("immobilisation", "Immobilisation",
               "Un bien que l'entité garde plusieurs années (mobilier, machines, véhicule). Il est inscrit au registre " \
               "des immobilisations et s'amortit."),
      Term.new("journal", "Journal",
               "Les écritures rangées par nature et dans l'ordre : achats, ventes, opérations diverses, et un journal par " \
               "compte de banque ou de caisse. Le grand livre dit les mêmes choses, compte par compte."),
      Term.new("grand-livre", "Grand livre",
               "Toutes les écritures d'un compte, dans l'ordre, avec le solde qui court. C'est là qu'on répond à " \
               "« d'où vient ce chiffre ? »."),
      Term.new("note-de-frais", "Note de frais, note de mission",
               "Une dépense avancée par quelqu'un pour la maison (avec ses tickets), ou des kilomètres parcourus pour " \
               "elle (note de mission). On l'encode, on la traite, puis on la rembourse."),
      Term.new("operation-diverse", "Opération diverse (OD)",
               "Une écriture tapée à la main, pour ce qu'aucune pièce ne produit : une régularisation de fin d'année, " \
               "son extourne, un reclassement d'un compte d'attente, une provision. Elle porte toujours un motif et, " \
               "si possible, sa pièce."),
      Term.new("pret", "Prêt reçu",
               "De l'argent prêté à la maison (comptes 17). Il gonfle la banque mais doit être rendu : ce n'est pas de " \
               "la marge."),
      Term.new("regularisation", "Régularisation",
               "Rattacher à la bonne année une charge ou un produit payé l'année d'avant ou d'après (comptes 490 à " \
               "493 : charges à reporter, produits acquis, charges à imputer, produits à reporter). Elle s'extourne " \
               "au 1er janvier."),
      Term.new("rapprocher", "Rapprocher",
               "Relier une ligne de banque à ce qu'elle paie ou encaisse : une facture, une note de frais, un séjour, le " \
               "compte d'un habitant, un versement Stripe. Le compte se déduit de la pièce : c'est plus sûr que " \
               "d'affecter à la main, et la dette se solde du même geste."),
      Term.new("lettrage", "Lettrage",
               "Pointer ensemble, sur le compte d'un fournisseur ou d'un client, la facture et ce qui la paie : leur " \
               "total fait zéro, ils reçoivent la même lettre (A, B…). Ce qui reste sans lettre, ce sont les postes " \
               "ouverts : ce qu'on doit encore, ou ce qu'on attend."),
      Term.new("rapprochement-bancaire", "Rapprochement bancaire",
               "Vérifier, à une date, que le solde de la banque selon son relevé est celui du compte 55 au grand " \
               "livre, et expliquer chaque euro d'écart : lignes pas encore passées, à-nouveau qui ne suit pas la " \
               "banque, écritures sans ligne de banque. À faire au moins au 31 décembre."),
      Term.new("regle", "Règle d'affectation",
               "Une consigne du type « si la communication contient Voo, propose tel compte ». Elle propose, elle ne " \
               "décide jamais : c'est toi qui acceptes ou refuses."),
      Term.new("releve", "Relevé de reversement",
               "Le document qui dit ce qu'on doit reverser à quelqu'un : un porteur d'activité, un artisan du " \
               "dépôt-vente, un partenaire d'hébergement. On le génère en brouillon, on le relit, puis on l'émet."),
      Term.new("solde-verifie", "Solde vérifié",
               "Le solde d'un compte en banque tel que le dernier relevé importé le donne. C'est le point de départ de " \
               "« Peut-on dépenser ? »."),
      Term.new("stripe", "Stripe et versement",
               "Stripe encaisse les paiements par carte, puis vire leur total sur la banque, commissions déduites : " \
               "c'est le versement. Une seule ligne de banque cache donc plusieurs ventes et des frais, que Claudy " \
               "ventile."),
      Term.new("suggestion", "Suggestion",
               "Une proposition d'affectation, faite par une règle ou par Jev (l'assistant qui lit les mails et les " \
               "pièces). Elle prépare le geste ; il faut encore l'accepter."),
      Term.new("tiers", "Tiers",
               "Toute personne ou organisation avec qui la maison échange de l'argent : fournisseur, client, prêteur. " \
               "Son IBAN sert à la payer."),
      Term.new("tva", "TVA",
               "La taxe comptée sur nos ventes (nous la devons à l'État), moins celle payée sur nos achats (nous la " \
               "récupérons). Seule une structure assujettie la déclare ; les autres la paient comme le reste du prix."),
      Term.new("grilles-tva", "Grille",
               "Une case numérotée de la déclaration TVA. Exemple : 03 pour les ventes à 21 %, 54 pour la TVA due, 59 pour " \
               "la TVA déductible, 71 pour ce qui reste à payer."),
      Term.new("tresorerie", "Ligne de trésorerie",
               "Un mouvement réel d'argent : une ligne du relevé bancaire, une entrée de caisse, une opération Stripe. " \
               "Toute la comptabilité part de là."),
      Term.new("ventiler", "Ventiler",
               "Répartir un même montant entre plusieurs comptes ou pôles. Par exemple, le paiement d'un séjour réparti " \
               "entre hébergement, repas et activités."),
      Term.new("virement-interne", "Virement interne",
               "De l'argent qui change de compte sans sortir de la maison : la caisse portée à la banque, un versement " \
               "Stripe. Il passe par le compte 580000, qui revient à zéro quand l'argent est arrivé.")
    ].index_by(&:key).freeze

    # L'aide de chaque écran, par `controller_path`, ou `controller_path#action`
    # quand une action dit autre chose que sa liste (la file « À affecter », la
    # fiche d'une ligne). Trois gestes au plus : au-delà, c'est un mode d'emploi,
    # et il a sa place dans le guide.
    PAGES = {
      "finance/accounting" => Page.new(
        "Le travail des comptables : les files dans l'ordre du circuit, la caisse et les repères. La situation de " \
        "chaque structure se lit dans Situation financière.",
        ["Commence par la première file qui n'est pas à jour : « Commencer » t'y emmène.",
         "Une file qui attend quelqu'un d'autre est montrée sans compter : rien à faire de ton côté.",
         "Compte la caisse du bar au moins une fois par semaine."],
        %w[a-affecter solde-verifie echeance]
      ),
      "finance/situation" => Page.new(
        "La page des administrateurs : comment va chaque structure aujourd'hui, ce qui l'attend dans les trois " \
        "mois, ce qui pèse plus loin, et ce qu'il faut trancher ensemble.",
        ["Lis d'abord le feu et la phrase de chaque structure : ils disent si on peut dépenser.",
         "Termine par « Ce qu'on doit trancher ensemble » : c'est l'ordre du jour que proposent les chiffres.",
         "Clique sur une structure (en haut à droite) pour voir le calcul, toutes les échéances et chaque prêteur."],
        %w[a-affecter solde-verifie pret dette echeance]
      ),
      "finance/guide" => Page.new(
        "Le mode d'emploi de la section : comment l'argent circule dans Claudy, ta routine et le lexique.",
        [], []
      ),
      "finance/treasury" => Page.new(
        "Le détail de la trésorerie de la Fondation : ce qu'il y a en banque, ce qui doit rentrer, ce qui doit sortir.",
        ["Vérifie que le solde correspond à la banque en ligne : sinon, un relevé manque (Banque & caisse › CODA).",
         "Parcours ce qui doit sortir : chaque montant a sa liste, cliquable."],
        %w[solde-verifie charge-fixe dette]
      ),
      "finance/general_accounts" => Page.new(
        "Le plan comptable : la liste numérotée des comptes dans lesquels on range chaque montant.",
        ["Cherche un compte par son numéro ou son nom avant d'en créer un : il existe presque toujours.",
         "« Écritures » compte celles de l'année choisie, toutes structures confondues ; l'à-nouveau en est une.",
         "Pour écarter les anciens : ouvre « Sans écriture », regarde la dernière écriture, puis désactive. " \
         "Le compte quitte les listes de choix, ses écritures restent.",
         "Ne modifie un compte qu'avec l'accord du comptable : c'est son plan."],
        %w[compte]
      ),
      "finance/legal_entities" => Page.new(
        "Les structures juridiques qui tiennent chacune leur comptabilité, et leurs comptes en banque.",
        ["Vérifie que chaque compte en banque a son IBAN (Banque & caisse › Comptes de trésorerie) : sans lui, " \
         "l'import des relevés ne le reconnaît pas."],
        %w[entite]
      ),
      "finance/fiscal_years" => Page.new(
        "Les exercices comptables de chaque entité, ouverts ou clôturés.",
        ["Un exercice se clôture une fois le bilan arrêté avec le comptable, jamais avant, et dans l'ordre des années.",
         "« Clôturer… » montre d'abord ce qui va se passer : rien n'est écrit avant le bouton de confirmation.",
         "Seul le dernier exercice clôturé d'une entité se rouvre, avec un motif."],
        %w[exercice cloture a-nouveau]
      ),
      "finance/fiscal_years#closing" => Page.new(
        "L'aperçu de la clôture : le résultat de l'année, son affectation et l'à-nouveau de l'année suivante.",
        ["Lis ce qui est en rouge (ce qui bloque) et en orange (ce qui mérite un regard) avant de clôturer.",
         "Choisis ce que devient l'à-nouveau de l'année suivante : le poser, remplacer celui qui existe, ou n'en poser aucun.",
         "Clôture : les écritures de l'année deviennent définitives."],
        %w[cloture affectation-resultat a-nouveau]
      ),
      "finance/cash_entries" => Page.new(
        "Le journal de trésorerie : tous les mouvements d'argent réels (banque, caisse, Stripe), un par ligne.",
        ["Cherche une ligne par un nom ou un mot de la communication, ou par son montant (45,90 trouve l'entrée " \
         "comme la sortie).",
         "Pour faire le travail, ouvre « À affecter » : c'est la file qui doit tomber à zéro."],
        %w[tresorerie a-affecter]
      ),
      "finance/cash_entries#unallocated" => Page.new(
        "La file des mouvements qu'il reste à expliquer. Ton travail : la vider, ligne par ligne ou par lots.",
        ["Clique « Proposer pour toutes les lignes affichées » : Jev et tes règles proposent, tu acceptes ce qui est " \
         "juste, lot par lot.",
         "Sinon, rapproche la ligne de ce qu'elle paie (facture, note de frais, séjour, habitant) : c'est le geste le " \
         "plus sûr.",
         "S'il n'y a rien à rapprocher, affecte-la à un compte et à un pôle. En cas de doute, laisse un commentaire " \
         "et passe à la suivante."],
        %w[affecter rapprocher suggestion ventiler]
      ),
      "finance/cash_entries#propositions" => Page.new(
        "Ce que Jev et tes règles proposent pour les lignes de la file que tu avais sous les yeux, rangé par lot.",
        ["Parcours chaque lot : décoche une ligne qui n'y a pas sa place, puis « Accepter les lignes cochées ».",
         "Une ligne douteuse se refuse seule : elle retourne dans la file sans proposition.",
         "Une ligne qui a une autre piste (séjour, facture, habitant) arrive décochée : rapproche-la dans la file."],
        %w[suggestion affecter rapprocher]
      ),
      "finance/cash_entries#show" => Page.new(
        "La fiche d'une ligne de trésorerie : d'où elle vient, à quoi elle est affectée, et son écriture.",
        ["Une recette de séjour ? Choisis le séjour dans « Rapprocher d'un séjour » : la ligne est ventilée et " \
         "comptabilisée d'un coup.",
         "Sinon, complète l'affectation jusqu'à couvrir tout le montant.",
         "Clique alors « Comptabiliser cette ligne ». Pour corriger après, clique « Modifier la ventilation » : " \
         "l'écriture est contre-passée, pas effacée.",
         "Si la ligne n'a rien à faire là, exclus-la avec un motif."],
        %w[affecter rapprocher ventiler comptabiliser contre-passer exclure]
      ),
      "finance/cash_reallocations" => Page.new(
        "Corriger la ventilation d'une ligne déjà affectée, même comptabilisée : ses comptes, ses pôles, ses " \
        "entités et ses montants, en un seul geste.",
        ["Change ce qui doit l'être, ajoute ou retire une part, puis enregistre : tout passe ensemble, ou rien.",
         "Si la ligne était comptabilisée, son écriture est contre-passée et la nouvelle ventilation se " \
         "comptabilise dès qu'elle couvre tout le montant.",
         "Une part qui rapproche une pièce (facture, séjour, note de frais) la garde. La retirer défait ce " \
         "rapprochement."],
        %w[ventiler contre-passer rapprocher]
      ),
      "finance/monthly_close" => Page.new(
        "La liste de contrôle du mois : tout ce qui doit être fait pour que le mois soit fini, calculé depuis les " \
        "données.",
        ["Ouvre-la au début du mois, sur le mois précédent.",
         "Traite les points dans l'ordre : chacun a son bouton qui mène au bon écran.",
         "Quand tout est vert, arrête le mois."],
        %w[arrete coda a-affecter decompte]
      ),
      "finance/compliance_deadlines" => Page.new(
        "L'échéancier : les dates légales à tenir (TVA, comptes annuels, impôts), en retard d'abord.",
        ["Commence par ce qui est en retard, puis les 30 prochains jours.",
         "Ouvre une échéance pour la démarrer, puis la clôturer quand c'est fait."],
        %w[echeance]
      ),
      "finance/compliance_obligations" => Page.new(
        "Les règles de l'échéancier : chaque obligation produit ses échéances, mois après mois ou année après année.",
        ["Vérifie qu'une obligation n'existe pas déjà avant d'en créer une.",
         "Une obligation ne se supprime pas : désactive-la si elle ne s'applique plus."],
        %w[echeance]
      ),
      "finance/coda_imports" => Page.new(
        "Le dépôt des relevés bancaires : chaque fichier ajoute ses mouvements à la trésorerie.",
        ["Télécharge le relevé dans la banque en ligne (CODA chez Triodos, Excel chez Beobank). " \
         "Un export Triodos qui réunit le compte à vue et l'épargne passe tel quel : chaque relevé va à son compte.",
         "Dépose-le ici. Redéposer un fichier déjà importé ne crée rien : pas de doublon à craindre.",
         "Les nouvelles lignes attendent ensuite dans « À affecter »."],
        %w[coda tresorerie a-affecter]
      ),
      "finance/cash_accounts" => Page.new(
        "Les comptes où l'argent se pose (banque, caisse, Stripe), et l'IBAN de chaque compte en banque.",
        ["Un compte en banque sans IBAN ? Clique « Ajouter l'IBAN » et recopie-le depuis la banque en ligne.",
         "Dépose ensuite son relevé dans Banque & caisse › CODA : il sera reconnu."],
        %w[coda tresorerie]
      ),
      "finance/allocation_rules" => Page.new(
        "Les règles qui proposent une affectation quand une ligne revient souvent (Voo, l'assurance, le bar…).",
        ["Crée une règle quand tu affectes plusieurs fois la même chose à la main.",
         "Regarde ses compteurs d'acceptations et de refus : une règle souvent refusée est à corriger."],
        %w[regle suggestion]
      ),
      "finance/cash_sheet" => Page.new(
        "La feuille de caisse du mois : chaque entrée ou sortie d'espèces, avec un motif.",
        ["Note chaque mouvement d'espèces avec son motif : le motif suffit à l'affecter.",
         "Compte la caisse chaque semaine pour repérer un écart pendant qu'on s'en souvient.",
         "Joins la photo de la feuille papier du mois : elle reste sous la main pour compléter les lignes."],
        %w[tresorerie affecter]
      ),
      "finance/cash_motifs" => Page.new(
        "Les motifs de la feuille de caisse, et le compte auquel chacun affecte.",
        ["Range les motifs du plus fréquent au plus rare : c'est l'ordre de la liste de saisie.",
         "Un motif ne se supprime pas : désactive-le."],
        %w[affecter compte]
      ),
      "finance/cash_counts" => Page.new(
        "Les comptages de caisse : billet par billet, la caisse dit si elle est juste.",
        ["Compte la caisse chaque semaine, en vingt secondes.",
         "Un écart se cherche tout de suite : sur sept jours on s'en souvient, sur trente plus personne."],
        %w[]
      ),
      "finance/stripe" => Page.new(
        "Les comptes Stripe (paiements par carte) et le compte où va chaque catégorie de ventes.",
        ["Vérifie la date du dernier import de chaque compte.",
         "Donne une correspondance à chaque nouvelle catégorie de ventes, sinon ses lignes restent à affecter."],
        %w[stripe ventiler]
      ),
      "finance/stripe_category_mappings" => Page.new(
        "Une correspondance : le compte et le pôle qui reçoivent une catégorie de ventes Stripe.",
        [], %w[stripe compte analytique]
      ),
      "finance/collection_cost" => Page.new(
        "Ce que coûte le fait d'être payé : les commissions Stripe, en euros et en pourcentage.",
        ["Dépose chaque mois le PDF des frais Stripe, à partir du 10 : Dashboard Stripe, Paramètres, Plans et " \
         "tarifs, Historique des factures. Le montant, lui, se relève seul chez Stripe."],
        %w[stripe]
      ),
      "finance/mail_messages" => Page.new(
        "Les mails arrivés sur l'adresse de la comptabilité, avec ce que Jev propose d'en faire.",
        ["Ouvre chaque mail : si c'est une facture, le bouton de création prépare la facture d'achat à partir " \
         "de la pièce.",
         "Sinon, ignore-le. Un mail ne sort de la file que par l'un de ces deux gestes."],
        %w[facture-achat suggestion]
      ),
      "finance/purchase_invoices" => Page.new(
        "Les factures reçues des fournisseurs, et où chacune en est.",
        ["Complète les factures « À traiter » : fournisseur, lignes, comptes, jusqu'à couvrir le total.",
         "Celles « À valider » attendent le oui d'un pôle ; celles « À payer » sont dans la file À payer.",
         "Clique sur « Échéance » pour voir d'abord ce qui presse : les factures échues sont sur fond rouge."],
        %w[facture-achat tiers compte]
      ),
      "finance/payables" => Page.new(
        "Tout ce que la maison doit virer, toutes dettes confondues, par échéance.",
        ["Choisis la structure, coche les virements et génère le fichier SEPA ; importe-le dans la banque en ligne (Triodos : Opérations › Importation) puis autorise-le.",
         "Sinon, fais les virements à la main dans la banque en ligne, avec la communication indiquée.",
         "Au prochain relevé, rapproche chaque virement de sa dette dans « À affecter » : elle passe alors payée."],
        %w[rapprocher facture-achat note-de-frais]
      ),
      "finance/liabilities" => Page.new(
        "Ce que la maison doit ou risque de devoir sans facture : une taxe réclamée, un arriéré, un litige.",
        ["Note le montant réclamé et ce que tu retiens, en restant prudent (le haut de la fourchette).",
         "Mets à jour quand la facture arrive ou que le litige se règle."],
        %w[dette]
      ),
      "finance/recurring_expenses" => Page.new(
        "Les charges fixes : ce que la maison paie à intervalle régulier, pour que la trésorerie le prévoie.",
        ["Ajoute une charge dès qu'un nouvel abonnement, prélèvement ou remboursement d'emprunt commence.",
         "Supprime-la quand il s'arrête."],
        %w[charge-fixe]
      ),
      "finance/third_parties" => Page.new(
        "Les tiers : fournisseurs, clients et prêteurs, avec leur IBAN.",
        ["Cherche avant de créer : un doublon éparpille les factures d'un même fournisseur.",
         "Un tiers ne se supprime pas : désactive-le."],
        %w[tiers]
      ),
      "finance/sales_invoices" => Page.new(
        "Les factures émises dans OkiOki : ce qu'elles facturent et si elles sont payées.",
        ["La facture d'un séjour s'enregistre depuis la page Accueil › Facturation, avec son numéro OkiOki. " \
         "Si elle couvre plusieurs séjours, rattache les suivants depuis sa fiche. " \
         "Toute autre facture, avec « Nouvelle facture » : son tiers et ses lignes, et l'écriture part au journal Ventes.",
         "Une vente déjà au grand livre (reprise Winbooks, journal tenu à la main) se met au registre avec " \
         "« Rattacher des écritures existantes » : aucune nouvelle écriture.",
         "Son paiement se rapproche depuis « À affecter », en un ou plusieurs virements."],
        %w[facture-vente rapprocher]
      ),
      "finance/expense_reports" => Page.new(
        "Les notes de frais et de mission : ce qu'une personne a avancé pour la maison, ou les kilomètres parcourus.",
        ["Encode la note avec ses lignes et, pour chaque ticket, sa photo ou la mention « fourni sur papier ». Pas de compte à choisir à ce stade.",
         "Un ticket papier reçoit un numéro : écris-le dessus, puis dépose les tickets dans le bac « Admin », attachés, dans la farde plastique à ton nom.",
         "Passe-la en traitement depuis sa fiche : attribue le compte de charge et le pôle de chaque ligne, elle reçoit son numéro et rejoint la file À payer.",
         "Rembourse, puis rapproche le virement."],
        %w[note-de-frais rapprocher]
      ),
      "finance/carrier_statements" => Page.new(
        "Les relevés de rémunération des porteurs d'activité et de la personne qui cuisine les repas.",
        ["Un repas servi s'y ajoute tout seul : le prix du client, moins les consommables, fois la part réglée dans Paramètres › Cuisine.",
         "Quand une société est payée à la place de la personne, la TVA sur les repas s'ajoute au total. Ne réencode pas sa facture : le relevé porte déjà la dette.",
         "Génère le relevé en brouillon et relis-le.",
         "Émets-le : il est alors figé, comptabilisé et envoyé au porteur, et rejoint la file À payer.",
         "Une erreur sur un relevé émis, pas encore payé ? Rouvre-le en brouillon : l'écriture est contre-passée, corrige ou retire ses lignes, puis réémets-le.",
         "Ses prestations sont déjà dans une facture reçue (celle de la SPRL, par exemple) ? Lie-le à cette facture : elle porte la charge et la dette, le relevé garde seulement la trace."],
        %w[releve]
      ),
      "finance/consignment_reports" => Page.new(
        "Le dépôt-vente : chaque mois, ce que les artisans ont vendu et ce qu'on leur doit.",
        ["Regarde qui a déclaré et qui reste muet ; relance si besoin.",
         "Vérifie le relevé, puis règle-le par virement ou en liant la facture de l'artisan."],
        %w[releve]
      ),
      "finance/revenue_share_agreements" => Page.new(
        "Les accords de partage des revenus d'un hébergement, et leurs relevés.",
        ["Génère le relevé de la période en brouillon, relis-le, puis émets-le."],
        %w[releve]
      ),
      "finance/revenue_share_statements" => Page.new(
        "Un relevé de partage de revenus : ce qu'on reverse au partenaire pour une période.",
        ["Relis le brouillon avant de l'émettre : un relevé émis ne se modifie plus."],
        %w[releve contre-passer]
      ),
      "finance/year_reviews" => Page.new(
        "La revue de l'année : tout ce qui a été affecté, compte par compte, et ce qui ne l'est pas encore.",
        ["Ouvre un compte et lis ses lignes : ce qui n'a rien à y faire se voit vite.",
         "Un mauvais compte ? Clique dessus, tape le bon, valide : la ligne et sa pièce changent ensemble.",
         "Le compte est juste ? « Tout est bon » le ferme et ouvre le suivant.",
         "Si une ligne arrive ensuite sur un compte déjà relu, il revient dans « À relire »."],
        %w[compte affecter ecriture contre-passer]
      ),
      "finance/ledger" => Page.new(
        "Le grand livre : toutes les écritures d'un compte, avec le solde qui court.",
        ["Choisis un compte et une période pour retrouver d'où vient un chiffre.",
         "Clique sur une écriture pour lire toutes ses lignes et la pièce d'où elle vient.",
         "Un mauvais compte ? Clique dessus, choisis le bon : la ligne et sa pièce changent ensemble.",
         "Avec une structure choisie, exporte ce compte ou tout le grand livre en Excel."],
        %w[grand-livre ecriture debit-credit]
      ),
      "finance/manual_entries" => Page.new(
        "Les opérations diverses : les écritures tapées à la main, pour ce qu'aucune pièce ne produit.",
        ["Une ligne par compte, au débit ou au crédit : le total des deux colonnes doit être égal.",
         "Donne toujours le motif, et joins la pièce quand il y en a une (calcul, mail du comptable).",
         "Une régularisation du 31 décembre s'extourne au 1er janvier : bouton « Extourner » sur sa fiche.",
         "Une opération fausse ne se modifie pas : elle se contre-passe."],
        %w[operation-diverse regularisation extourne contre-passer]
      ),
      "finance/carried_items" => Page.new(
        "Les montants reportés : ce que l'année d'avant attendait ou devait encore (comptes 404 et 490 à 493), et ce qui l'a soldé depuis.",
        ["Choisis la structure et l'exercice que tu prépares à clôturer.",
         "Sous chaque montant ouvert, Claudy montre les mouvements du même montant dans l'année. Vérifie le nom et la communication, puis « Solder avec ce mouvement ».",
         "Une charge ou un produit à reporter (490, 493) a déjà été payé : il s'extourne par une opération diverse.",
         "Ce qui reste ouvert le 31 décembre, c'est ce qu'on attend ou ce qu'on doit vraiment encore."],
        %w[regularisation extourne a-nouveau operation-diverse]
      ),
      "finance/bank_reconciliations" => Page.new(
        "Le rapprochement bancaire : à une date, le solde de chaque banque et de la caisse selon le relevé, contre le grand livre.",
        ["Choisis la structure et la date : le 31 décembre pour clôturer.",
         "Si le dernier relevé est plus ancien que la date, dépose d'abord le CODA (ou l'export Beobank, ou compte la caisse).",
         "Passe les lignes pas encore au grand livre (À affecter) : c'est presque toujours tout l'écart.",
         "Un écart d'ouverture veut dire que l'à-nouveau ne suit pas la banque : vois-le avec le comptable.",
         "Rapproché = zéro écart. C'est ce que le comptable demande à la clôture."],
        %w[rapprochement-bancaire coda a-nouveau grand-livre]
      ),
      "finance/internal_transfers" => Page.new(
        "Les virements internes : l'argent parti d'un compte (la caisse, la banque, Stripe) et pas encore arrivé sur l'autre.",
        ["Commence par la caisse : qui a pris des espèces et ne les a pas encore rendues.",
         "Suis la piste quand il y en a une : l'autre moitié est souvent déjà dans Claudy, à affecter en 580000.",
         "Deux lignes vont ensemble et Claudy ne l'a pas vu ? Coche-les et pointe-les. Si le total ne fait pas zéro, le reste demeure ouvert.",
         "À la clôture, le solde devrait être à zéro : ce qui reste passe tel quel dans l'à-nouveau."],
        %w[virement-interne a-nouveau grand-livre]
      ),
      "finance/journals" => Page.new(
        "Les journaux : toutes les écritures d'un exercice, rangées par nature et dans l'ordre où elles sont datées.",
        ["Choisis la structure et l'exercice, puis ouvre un journal : achats, ventes, ou le compte de banque que tu cherches.",
         "Dans un journal, prends un mois ou cherche un mot, un tiers, un compte.",
         "La référence d'une écriture ouvre sa fiche : ses lignes et la pièce d'où elle vient.",
         "Les numéros doivent se suivre. S'il en manque un, Claudy te dit lequel."],
        %w[journal ecriture debit-credit grand-livre]
      ),
      "finance/journal_entries" => Page.new(
        "La fiche d'une écriture : ses lignes, la pièce d'où elle vient, et ce qui l'a corrigée.",
        ["Vérifie que chaque compte est le bon.",
         "Un mauvais compte se change depuis le grand livre. Pour un montant ou une date, ouvre la pièce d'origine : une écriture se contre-passe.",
         "Un compte ouvre son grand livre sur l'exercice."],
        %w[ecriture journal contre-passer]
      ),
      "finance/letterings" => Page.new(
        "Le lettrage : sur les comptes fournisseurs (44) et clients (40), pointer chaque facture avec ce qui la paie.",
        ["Commence par « (sans tiers) » : donne à chaque paiement le fournisseur ou le client qu'il paie.",
         "Puis « Lettrer les paires évidentes » : Claudy pointe tout seul une facture et un paiement du même montant.",
         "Pour le reste, ouvre un tiers, coche les lignes qui vont ensemble (leur total doit faire zéro) et lettre-les.",
         "Ce qui reste ouvert à la clôture, c'est ce qu'on doit vraiment, ou ce qu'on attend vraiment."],
        %w[lettrage tiers grand-livre]
      ),
      "finance/trial_balance" => Page.new(
        "La balance : le report, les mouvements et le solde de chaque compte sur une période. Débits et crédits doivent être égaux.",
        ["Si les totaux ne sont pas égaux, signale-le : c'est une erreur à corriger.",
         "Clique sur un compte pour lire ses lignes au grand livre.",
         "Avec une structure choisie, exporte la balance en Excel."],
        %w[balance debit-credit compte]
      ),
      "finance/third_party_balance" => Page.new(
        "La balance des tiers : à une date, ce qu'on doit à chaque fournisseur, ou ce que chaque client nous doit.",
        ["Choisis Fournisseurs ou Clients, la structure et la date.",
         "Le solde en tête de liste est la plus grosse dette : compare-le aux factures « À payer ».",
         "La ligne « (sans tiers) » est de l'argent posé sans dire à qui : retrouve sa pièce au grand livre.",
         "Clique sur un compte pour lire, ligne par ligne, d'où vient le solde."],
        %w[tiers balance grand-livre]
      ),
      "finance/analytic_balance" => Page.new(
        "Ce que chaque pôle rapporte et coûte, sur une période.",
        ["Regarde la part « non affecté » : plus elle est grande, moins les chiffres des pôles sont fiables."],
        %w[analytique]
      ),
      "finance/vat_returns" => Page.new(
        "La TVA d'une structure assujettie : les grilles de chaque trimestre, calculées depuis le grand livre.",
        ["Ouvre le trimestre et précise le régime des pièces en attente : elles ne comptent dans aucune grille.",
         "Recopie les grilles dans Intervat, au plus tard le 25 du mois qui suit.",
         "Reviens noter le dépôt : les grilles se figent, et une pièce arrivée ensuite ira dans le trimestre suivant."],
        %w[tva grilles-tva grand-livre]
      ),
      "finance/vat_listings" => Page.new(
        "Le listing annuel : ce que chaque client assujetti nous a acheté dans l'année, à déposer pour le 31 mars.",
        ["Complète le numéro de TVA des clients qui n'en ont pas, s'ils sont assujettis.",
         "Écarte un client qui ne fait que des opérations exemptées (article 44) : il ne se déclare pas."],
        %w[tva tiers]
      ),
      "finance/annual_accounts" => Page.new(
        "Le bilan et le compte de résultats d'un exercice, rangés comme la Banque nationale les demande, à côté de l'année d'avant.",
        ["Choisis l'exercice ; coche « Détail par compte » pour voir d'où vient chaque montant.",
         "Lis les avertissements en orange : tant qu'il y en a, les chiffres sont provisoires.",
         "Une année dont les comptes approuvés sont enregistrés se lit d'après eux ; le cadre des écarts dit ce qui les sépare du grand livre.",
         "Le CSV et l'export pour le comptable reprennent ces chiffres.",
         "« Préparer le PV » écrit le procès-verbal qui les approuve."],
        %w[bilan compte-resultats affectation-resultat]
      ),
      "finance/annual_minutes" => Page.new(
        "Le procès-verbal de la réunion qui approuve les comptes annuels, écrit par Claudy à partir des chiffres de l'exercice.",
        ["Dis quand et où la réunion se tient, et qui y participe : l'an prochain, Claudy s'en souviendra.",
         "Le document arrive dans Documents, dossier « Gouvernance › PV annuels ». Il se modifie sur place et se télécharge en PDF ou ODT.",
         "Complète les passages « à compléter » après la réunion : votes, conflits d'intérêts, heure de fin. Claudy ne les devine jamais."],
        %w[bilan compte-resultats affectation-resultat]
      ),
      "finance/fixed_assets" => Page.new(
        "Le registre des immobilisations : les biens durables, ce qui en est déjà amorti, et les dotations de l'année.",
        ["Inscris chaque bien durable avec sa valeur, sa date et sa durée d'utilisation.",
         "En fin d'année, avant la clôture, « Passer les dotations » écrit la charge de l'année.",
         "Le cadre du bas compare le registre au grand livre : un écart, c'est un bien oublié."],
        %w[immobilisation amortissement]
      ),
      "finance/accountant_exports" => Page.new(
        "Tout un exercice d'une entité, en un fichier ZIP pour le comptable.",
        ["Choisis l'exercice et télécharge : le comptable ouvre chaque fichier dans son tableur."],
        %w[grand-livre balance bilan]
      ),
      "finance/budgets" => Page.new(
        "Le budget d'une année, entité par entité : une ligne par pôle et par compte, face au réel de référence.",
        ["Tant que rien n'est enregistré, chaque case propose le réel des 12 derniers mois : corrige ce qui va changer, puis enregistre.",
         "Vide une case pour retirer la ligne ; « Ajouter une ligne » pour un compte qui n'a pas bougé.",
         "Le résultat prévu se recalcule pendant la saisie. S'il est négatif, le budget prévoit un déficit."],
        %w[analytique compte entite]
      ),
      "finance/cross_check" => Page.new(
        "Le contrôle croisé du mois : l'argent encaissé en regard de ce que les séjours ont facturé.",
        ["Un écart n'est pas une erreur : c'est ce qui reste à encaisser plus ce qui reste à affecter."],
        %w[a-affecter]
      )
    }.freeze

    # La routine de la personne qui tient la comptabilité, de la plus fréquente
    # à la plus rare. Les gestes renvoient aux écrans ; le détail vit dans
    # l'aide de chacun.
    ROUTINE = [
      ["Chaque semaine", [
        Task.new("Vider la boite de réception : chaque facture reçue devient une facture d'achat", :finance_mail_messages_path),
        Task.new("Importer les relevés bancaires", :finance_coda_imports_path),
        Task.new("Affecter ou rapprocher les nouvelles lignes", :finance_unallocated_cash_entries_path),
        Task.new("Faire les virements de la file À payer", :finance_payables_path),
        Task.new("Compter la caisse", :new_finance_cash_count_path)
      ]],
      ["Au début de chaque mois", [
        Task.new("Ouvrir l'arrêté du mois précédent et suivre ses étapes", :finance_monthly_close_path),
        Task.new("Émettre les relevés des porteurs d'activité", :finance_carrier_statements_path),
        Task.new("Vérifier et régler le dépôt-vente", :finance_consignment_reports_path),
        Task.new("Regarder l'échéancier : ce qui tombe dans le mois", :finance_compliance_deadlines_path)
      ]],
      ["Chaque année", [
        Task.new("Passer les dotations aux amortissements de l'année", :finance_fixed_assets_path),
        Task.new("Lire les comptes annuels et les envoyer au comptable", :finance_annual_accounts_path),
        Task.new("Une fois les comptes arrêtés, clôturer l'exercice (l'à-nouveau suit)", :finance_fiscal_years_path),
        Task.new("Préparer le PV qui approuve les comptes, dans les six mois de la clôture", :finance_annual_accounts_path)
      ]]
    ].freeze

    # Le circuit de l'argent, en cinq temps : l'idée à comprendre avant tout le
    # reste, c'est que tout part d'un mouvement réel.
    CIRCUIT = [
      ["Un mouvement d'argent entre", "Le relevé de banque, la caisse ou Stripe apporte une ligne de trésorerie."],
      ["Tu dis ce qu'il est", "Tu le rapproches de ce qu'il paie, ou tu l'affectes à un compte et à un pôle."],
      ["Claudy écrit la comptabilité", "La ligne se comptabilise : débit et crédit se génèrent tout seuls."],
      ["Les états se remplissent", "Grand livre, balance et analytique lisent ces écritures."],
      ["Le mois se ferme", "L'arrêté vérifie que rien n'a été oublié, puis fige le mois."]
    ].freeze

    def self.terms = TERMS.values.sort_by { |term| I18n.transliterate(term.word).downcase }

    def self.term(key) = TERMS.fetch(key)

    # L'aide d'une action précise d'abord, celle de l'écran ensuite.
    def self.page(controller_path, action_name)
      PAGES["#{controller_path}##{action_name}"] || PAGES[controller_path]
    end
  end
end
