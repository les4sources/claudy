module Pricing
  # Registre central des barèmes — paramétré, jamais hardcodé en vue (AC-T2-16).
  # Source unique des prix de la tranche 2 (structures observées chez Malau,
  # cf. PRD §3.2 + matrice ISA section G). Tous les montants sont TVAC, en cents.
  #
  # Les barèmes hébergement utilisent la formule fermée dégressive + forfaits
  # nommés (Q3 hybride). Les autres structures (camping €/pers/nuit, salle au
  # forfait, repas €/pers, Pizza Party forfait + €/pers, van forfait/nuit) sont
  # exposées comme tarifs unitaires consommés par PricingModel.
  module Catalog
    module_function

    # Part de l'acompte par défaut (Q : acompte 50 % configurable, AC-T2-16).
    DEFAULT_DEPOSIT_RATE = 0.5

    # Supplément chien standardisé (Q2) : 50 € / chien / séjour, plafonné à un
    # seul chien dans le flow auto (multi-chiens hors flow, traité par Malau).
    DOG_SUPPLEMENT_CENTS = 5_000

    # Barèmes hébergement par nom canonique de Lodging.
    LODGING_RATES = {
      # Forfait semaine RETIRÉ (décision Michael 2026-09-08) : à 2 410 €, sept
      # nuits coûtaient MOINS que quatre (2 550 € par la formule). Un forfait
      # qui fait DÉCROÎTRE le prix quand le séjour s'allonge n'est pas une
      # remise, c'est un trou dans le barème. Sept nuits repassent donc à la
      # formule : 750 + 6 × 600 = 4 350 €.
      #
      # La ligne `lodging.le_grand_duc.package_7` déjà semée en base devient
      # INERTE — `Catalog.lodging_rate` ne lit les clés `package_*` que pour les
      # durées déclarées ICI. Elle peut donc subsister en production sans effet.
      "Le Grand-Duc" => Pricing::LodgingRate.new(
        name: "Le Grand-Duc",
        first_night_cents: 75_000,   # nuit 1 = 750 €
        extra_night_cents: 60_000    # nuits suivantes = 600 €
      ),
      "La Hulotte" => Pricing::LodgingRate.new(
        name: "La Hulotte",
        first_night_cents: 48_500,   # 1 nuit semaine ≈ 485 €
        extra_night_cents: 26_000
      ),
      "La Chevêche" => Pricing::LodgingRate.new(
        name: "La Chevêche",
        first_night_cents: 27_500,   # 1 nuit 260-275 €
        extra_night_cents: 20_000,
        named_packages: {
          3 => { label: "forfait 3 nuits", amount_cents: 67_500 } # 675 €
        }
      ),
      "Tiny house" => Pricing::LodgingRate.new(
        name: "Tiny house",
        first_night_cents: 7_000,    # 70 €/nuit, linéaire
        extra_night_cents: 7_000
      )
    }.freeze

    # Barème des GÎTES tel qu'il est publié sur https://www.les4sources.be/sejours/tarifs
    # (relevé le 2026-09-08, epic #260 décision 1). Il remplace la formule
    # « première nuit + nuits suivantes » pour les trois gîtes : sur les cinq
    # durées nommées par le site, l'ancienne formule n'était juste qu'une fois.
    #
    # Cinq briques, et rien d'autre. `Pricing::LodgingSchedule` compose la suite
    # de nuits la moins chère avec elles (décision 2) — on ne paie jamais plus
    # pour moins.
    #
    #   weeknight                : nuit du dimanche au jeudi ;
    #   weekend_night_low_season : nuit du vendredi ou du samedi, vendue à
    #                              l'unité UNIQUEMENT du 15 novembre au 14 mars ;
    #   weekend_2_nights         : la paire vendredi + samedi, toute l'année ;
    #   package_4_nights         : 4 nuits semaine consécutives (lundi → vendredi) ;
    #   package_6_nights         : 4 nuits semaine + la paire week-end (lundi → dimanche).
    #
    # La Tiny house n'est pas sur le site : elle garde sa formule linéaire dans
    # `LODGING_RATES`.
    LODGING_SITE_RATES = {
      "La Chevêche" => {
        "weeknight"                =>  20_000, # 200 €
        "weekend_night_low_season" =>  26_000, # 260 €
        "weekend_2_nights"         =>  48_000, # 480 €
        "package_4_nights"         =>  78_000, # 780 €
        "package_6_nights"         =>  99_500  # 995 €
      }.freeze,
      "La Hulotte" => {
        "weeknight"                =>  40_000, # 400 €
        "weekend_night_low_season" =>  48_500, # 485 €
        "weekend_2_nights"         =>  91_000, # 910 €
        "package_4_nights"         => 149_000, # 1 490 €
        "package_6_nights"         => 190_000  # 1 900 €
      }.freeze,
      "Le Grand-Duc" => {
        "weeknight"                =>  65_000, # 650 €
        "weekend_night_low_season" =>  75_000, # 750 €
        "weekend_2_nights"         => 135_000, # 1 350 €
        "package_4_nights"         => 241_000, # 2 410 €
        "package_6_nights"         => 290_000  # 2 900 €
      }.freeze
    }.freeze

    # Libellés lisibles des briques, pour Paramètres > Tarifs et le devis.
    LODGING_BRICK_LABELS = {
      "weeknight"                => "nuit en semaine",
      "weekend_night_low_season" => "nuit de week-end (15 nov – 14 mars)",
      "weekend_2_nights"         => "forfait week-end (2 nuits)",
      "package_4_nights"         => "forfait du lundi au vendredi (4 nuits)",
      "package_6_nights"         => "forfait du lundi au dimanche (6 nuits)"
    }.freeze

    # Camping / bivouac : €/pers/nuit (tente uniquement — hamac géré via RentalItem).
    CAMPING_PER_PERSON_NIGHT_CENTS = {
      "tente" => 750  # 7,50 €/pers/nuit
    }.freeze

    # Hamacs (RentalItem) : prix/nuit/unité, lookup DB avec fallback.
    # Disponibles mai-octobre ; les objets physiques sont dans rental_items.
    #
    # Source de vérité : https://www.les4sources.be/sejours/tarifs — « Location
    # hamac/tarp/matelas isolant : 10 € » (epic #260, décision 7). Le site ne
    # distingue pas simple et double : les deux valent 10 €/nuit. Les anciennes
    # valeurs (750 / 1 500) sont réalignées en base par
    # `rates:align_hamacs_with_website`.
    HAMAC_FALLBACK_CENTS = {
      "simple" => 1_000, # 10 €/nuit fallback si RentalItem absent
      "double" => 1_000  # 10 €/nuit fallback
    }.freeze

    # Montants d'origine, AVANT l'alignement sur le site. Ils ne servent qu'à la
    # tâche de réalignement : une ligne `rates` ou un `RentalItem` qui les porte
    # encore n'a jamais été édité à la main, on peut le corriger sans rien perdre.
    HAMAC_LEGACY_CENTS = {
      "simple" => 750,
      "double" => 1_500
    }.freeze

    # Nom du `RentalItem` physique pour chaque type de hamac.
    HAMAC_RENTAL_ITEM_NAMES = {
      "simple" => "Hamac simple",
      "double" => "Hamac double"
    }.freeze

    # Draps (epic #260, décision 6) : option du funnel, facturée par LIT, pas par
    # nuit — 10 € le lit simple, 20 € le lit double sur la page tarifs du site.
    LINEN_FALLBACK_CENTS = {
      "single_bed" => 1_000, # 10 € par lit simple
      "double_bed" => 2_000  # 20 € par lit double
    }.freeze

    LINEN_LABELS = {
      "single_bed" => "Draps pour lit simple",
      "double_bed" => "Draps pour lit double"
    }.freeze

    # Brouette de bûches (epic #260, décision 6) : INCLUSE d'office à La Chevêche
    # et au Grand-Duc. La Hulotte n'a pas de poêle — elle n'affiche rien. Jamais
    # une ligne de prix ni un champ de saisie : c'est une information.
    LODGINGS_WITH_FIREWOOD = ["La Chevêche", "Le Grand-Duc"].freeze
    FIREWOOD_NOTICE = "Une brouette de bûches incluse, les suivantes à 10 €".freeze

    # Van / camping-car : forfait/nuit/véhicule.
    VAN_PER_NIGHT_CENTS = 1_500 # 15 €/nuit

    # Terrasse : forfait €/pers/JOUR (occupation d'un jour, ex. BBQ de randonneurs).
    # ADMIN UNIQUEMENT — jamais proposé sur le funnel public (décision Michael,
    # 2026-07-20). Persisté en `CampingBooking` de `kind: "terrasse"`, un par jour.
    TERRACE_PER_PERSON_DAY_CENTS = 250 # 2,50 €/pers/jour

    # Salles & cuisine pro — tarifs semaine.
    # Source de vérité : https://www.les4sources.be/sejours/tarifs (relevé le
    # 2026-09-06, epic #234 décision 3). Périodes :
    # "journee" | "demi_journee" | "soiree" | "journee_et_soiree".
    #
    # La demi-journée (matin OU après-midi) n'a pas de ligne à elle : le site
    # la range avec la soirée, au même prix (« Demi-journée / Soirée »). Elle lit
    # donc le tarif « soiree » (`HALF_DAY_PRICED_AS`), y compris la ligne de
    # Paramètres > Tarifs : un seul montant à tenir pour les deux.
    #
    # `journee_et_soiree` = journée + « forfait soir » du site (prolongation
    # jusqu'à 23 h) : petite +30, grande +60, les deux salles +90. La cuisine pro
    # n'a PAS de forfait soir sur le site — sa journée + soirée vaut sa journée.
    HALL_RATES = {
      "grande_salle" => {
        "journee"           => 29_000,  # 290 €
        "soiree"            => 19_000,  # 190 €
        "journee_et_soiree" => 35_000   # 290 + forfait soir 60 €
      }.freeze,
      "petite_salle" => {
        "journee"           => 14_000,  # 140 €
        "soiree"            =>  9_000,  # 90 €
        "journee_et_soiree" => 17_000   # 140 + forfait soir 30 €
      }.freeze,
      "cuisine_pro" => {
        "journee"           => 11_000,  # 110 €
        "soiree"            =>  7_000,  # 70 €
        "journee_et_soiree" => 11_000   # 110 — pas de forfait soir cuisine
      }.freeze,
      # Remise DUO (décision Michael 2026-07-20, reprise par l'epic #234
      # décision 6) : Grande Salle ET Petite Salle le MÊME jour, la MÊME période,
      # valent la colonne « Les deux salles » du site — forfaits compris.
      "deux_salles" => {
        "journee"           => 39_000,  # 390 € (au lieu de 290 + 140 = 430)
        "soiree"            => 25_000,  # 250 €
        "journee_et_soiree" => 48_000   # 390 + forfait soir 90 €
      }.freeze
    }.freeze

    # Tarifs week-end : soirée du vendredi, samedi et dimanche (epic #234
    # décision 4 — la JOURNÉE du vendredi reste en semaine, le site ouvrant le
    # week-end à 18h30). La classification vit dans `Pricing::HallGrid`.
    HALL_RATES_WEEKEND = {
      "grande_salle" => {
        "journee"           => 38_000,  # 380 €
        "soiree"            => 25_000,  # 250 €
        "journee_et_soiree" => 45_500   # 380 + forfait soir 75 €
      }.freeze,
      "petite_salle" => {
        "journee"           => 19_000,  # 190 €
        "soiree"            => 12_000,  # 120 €
        "journee_et_soiree" => 23_000   # 190 + forfait soir 40 €
      }.freeze,
      "cuisine_pro" => {
        "journee"           => 15_000,  # 150 €
        "soiree"            =>  9_500,  # 95 €
        "journee_et_soiree" => 15_000   # 150 — pas de forfait soir cuisine
      }.freeze,
      # Remise DUO week-end (cf. HALL_RATES["deux_salles"]).
      "deux_salles" => {
        "journee"           => 49_500,  # 495 € (au lieu de 380 + 190 = 570)
        "soiree"            => 33_500,  # 335 €
        "journee_et_soiree" => 61_000   # 495 + forfait soir 115 €
      }.freeze
    }.freeze

    # Forfaits multi-jours du site (epic #234 phase 2). Ils portent la JOURNÉE
    # des jours couverts ; une soirée ajoutée par-dessus se facture au « forfait
    # soir » de la grille du jour (dérivé : journée + soirée − journée).
    #
    # Semaine : « 2 jours » (deux jours consécutifs) et « 5 jours » (la semaine
    # complète, retenue dès 3 jours consécutifs entre lundi et vendredi quand
    # elle est moins chère).
    HALL_PACKAGES = {
      "grande_salle" => { "deux_jours" =>  54_000, "cinq_jours" =>  99_000 }.freeze,
      "petite_salle" => { "deux_jours" =>  27_000, "cinq_jours" =>  52_500 }.freeze,
      "cuisine_pro"  => { "deux_jours" =>  21_000, "cinq_jours" =>  32_000 }.freeze,
      "deux_salles"  => { "deux_jours" =>  75_000, "cinq_jours" => 140_000 }.freeze
    }.freeze

    # Week-end : « 2 jours » et le forfait « du vendredi 18h30 au dimanche soir ».
    HALL_PACKAGES_WEEKEND = {
      "grande_salle" => { "deux_jours" => 72_000, "forfait_weekend" => 79_000 }.freeze,
      "petite_salle" => { "deux_jours" => 36_000, "forfait_weekend" => 39_000 }.freeze,
      "cuisine_pro"  => { "deux_jours" => 28_500, "forfait_weekend" => 29_000 }.freeze,
      "deux_salles"  => { "deux_jours" => 94_000, "forfait_weekend" => 99_000 }.freeze
    }.freeze

    # Période « demi-journée » (Michael, 2026-11-03) : même tarif que la soirée,
    # semaine comme week-end — mais c'est une occupation de JOUR (grille de la
    # journée un vendredi, couverte par les forfaits de journées).
    HALF_DAY_PERIOD    = "demi_journee".freeze
    HALF_DAY_PRICED_AS = "soiree".freeze

    # Alias rétrocompatible — rate du forfait journée par kind.
    HALL_PER_DAY_CENTS = HALL_RATES.transform_values { |r| r["journee"] }.freeze

    # Cuisine : €/pers (epic Cuisine #219). Les libellés vivent dans
    # `MealOrder::KIND_LABELS` — source unique pour les vues comme pour le seed.
    MEAL_PER_PERSON_CENTS = {
      "repas"         => 1_500, # un repas, midi ou soir
      "petit_dejeuner" => 1_000,
      "gouter"        => 700,   # le goûter, service facturable à part (issue #238)
      "trio"          => 3_500, # midi + goûter + soir — PRIX DE FORMULE, plus un type
      "buffet_vege"   => 1_200,
      "buffet_viande" => 1_400,
      "apero"         => 500    # provisoire, à ajuster dans Paramètres > Tarifs
    }.freeze

    # Pizza Party : forfait + €/pâton (40 € allumage + 5 € par pâton, un pâton par
    # personne). Prix du site confirmé par Michael le 2026-11-30.
    PIZZA_PARTY_BASE_CENTS = 4_000
    PIZZA_PARTY_PER_PERSON_CENTS = 500

    # Part d'un événement qui revient à ses organisateurs, une fois les frais
    # fixes déduits (epic #245). 70 % par défaut, mais le taux est PAR
    # ÉVÉNEMENT : les 30 % retenus sont contestés, et le disc golf n'en laisse
    # aucun.
    EVENT_ORGANIZER_SHARE_PERCENT = 70

    # Rémunération d'un porteur d'activité (epic #244) : €/heure de prestation,
    # PAR PRESTATION et non par participant. 40 €/h, tarif horaire uniforme
    # intra-collectif ; une activité peut le surcharger
    # (`experiences.carrier_hourly_rate_cents`).
    ACTIVITY_CARRIER_HOURLY_CENTS = 4_000

    # Ce qu'une société qui paie le porteur à notre place (la SRL) lui doit de
    # l'heure, sur son compte gérant : elle facture 40 €/h à la Fondation et lui
    # en doit 30 (Michael, 2026-12-29).
    ACTIVITY_CARRIER_PERSON_HOURLY_CENTS = 3_000

    # Indemnité kilométrique d'une note de mission (epic #241, phase 2), en
    # CENTS PAR KILOMÈTRE : 47 cents, soit 0,47 €/km.
    #
    # ⚠️ L'epic annonce « 4 700 cents ». Pris au pied de la lettre, ça donne
    # 47 €/km — un aller-retour Yvoir–Gembloux remboursé 3 948 €. Aucun barème
    # kilométrique ne ressemble à ça (le barème belge tourne autour de 0,43 €).
    # On retient donc la lecture arithmétiquement cohérente, et la valeur exacte
    # est à confirmer par Michael : elle s'édite dans Paramètres > Tarifs sans
    # redéploiement, c'est bien pour ça qu'elle est un barème et pas une
    # constante.
    MILEAGE_PER_KM_CENTS = 47

    # Packs de coworking (epic #126, Phase 1) : prix par nombre de journées.
    COWORKING_PACKS = {
      1  =>  2_000, # 20 €
      5  =>  8_000, # 80 €
      10 => 16_000, # 160 €
      20 => 30_000  # 300 €
    }.freeze

    # ------------------------------------------------------------------
    # Façade de lecture (issue #124) : BASE D'ABORD, constantes en repli.
    #
    # Chaque accesseur ci-dessous interroge `Pricing::Rates` (table `rates`,
    # mémoïsée pour la requête) puis retombe sur la constante codée juste
    # au-dessus quand la clé n'est pas paramétrée. Les constantes restent la
    # source du seed (`rake rates:seed_from_catalog`) et le filet de sécurité :
    # à barème identique en base, aucun devis ne bouge.
    #
    # Les consommateurs (PricingModel, drafts, vues) DOIVENT passer par ces
    # méthodes et non plus lire les constantes directement.
    # ------------------------------------------------------------------

    # Slug de clé stable pour un nom d'hébergement ("La Chevêche" → la_cheveche).
    def lodging_key(name)
      I18n.transliterate(name.to_s).tr("-", " ").parameterize(separator: "_")
    end

    # Prix d'un pack de coworking — table `rates` (issue #124) d'abord,
    # constante en repli, comme le reste de la façade.
    def coworking_pack_cents(days)
      fallback = COWORKING_PACKS[days.to_i]
      return nil if fallback.nil?

      Pricing::Rates.cents_or("coworking.pack_#{days.to_i}", fallback)
    end

    EVENT_ORGANIZER_SHARE_KEY = "event.organizer_share".freeze

    # Taux par défaut des organisateurs, en POURCENTS entiers (la clé est
    # stockée en `percent`, comme le taux d'acompte).
    def event_organizer_share_percent
      Pricing::Rates.cents_or(EVENT_ORGANIZER_SHARE_KEY, EVENT_ORGANIZER_SHARE_PERCENT)
    end

    # Tarif horaire général d'un porteur. Avec `on:`, c'est le tarif EN VIGUEUR
    # à cette date (barèmes datés, issue #156) : c'est ce qui permet de figer la
    # rémunération d'une prestation au tarif du jour du créneau, même si le
    # tarif a changé depuis. Sans version couvrant la date, on retombe sur le
    # tarif courant, puis sur la constante.
    def activity_carrier_hourly_cents(on: nil)
      dated = on.present? ? Pricing::Rates.cents(ACTIVITY_CARRIER_HOURLY_KEY, on: on) : nil

      dated || Pricing::Rates.cents_or(ACTIVITY_CARRIER_HOURLY_KEY, ACTIVITY_CARRIER_HOURLY_CENTS)
    end

    ACTIVITY_CARRIER_HOURLY_KEY = "activity.carrier_hourly".freeze
    ACTIVITY_CARRIER_PERSON_HOURLY_KEY = "activity.carrier_person_hourly".freeze

    # Ce que la société doit au porteur de l'heure, en vigueur à une date (même
    # repli que le tarif général).
    def activity_carrier_person_hourly_cents(on: nil)
      dated = on.present? ? Pricing::Rates.cents(ACTIVITY_CARRIER_PERSON_HOURLY_KEY, on: on) : nil

      dated || Pricing::Rates.cents_or(ACTIVITY_CARRIER_PERSON_HOURLY_KEY, ACTIVITY_CARRIER_PERSON_HOURLY_CENTS)
    end

    # Indemnité kilométrique EN VIGUEUR à une date (epic #241, phase 2). Le
    # barème change d'une année à l'autre : une note de mission de mars doit
    # rester payée au taux de mars, même relue en décembre. Sans version
    # couvrant la date, on retombe sur le taux courant, puis sur la constante.
    def mileage_per_km_cents(on: nil)
      dated = on.present? ? Pricing::Rates.cents(MILEAGE_PER_KM_KEY, on: on) : nil

      dated || Pricing::Rates.cents_or(MILEAGE_PER_KM_KEY, MILEAGE_PER_KM_CENTS)
    end

    MILEAGE_PER_KM_KEY = "mileage.per_km".freeze

    def default_deposit_rate
      Pricing::Rates.rate_or("deposit.default_rate", DEFAULT_DEPOSIT_RATE)
    end

    def dog_supplement_cents
      Pricing::Rates.cents_or("dog.supplement", DOG_SUPPLEMENT_CENTS)
    end

    def camping_per_person_night_cents(kind)
      return nil unless CAMPING_PER_PERSON_NIGHT_CENTS.key?(kind.to_s)

      Pricing::Rates.cents_or("camping.#{kind}_per_person_night",
                              CAMPING_PER_PERSON_NIGHT_CENTS[kind.to_s])
    end

    def van_per_night_cents
      Pricing::Rates.cents_or("van.per_night", VAN_PER_NIGHT_CENTS)
    end

    def terrace_per_person_day_cents
      Pricing::Rates.cents_or("terrace.per_person_day", TERRACE_PER_PERSON_DAY_CENTS)
    end

    def meal_per_person_cents(kind)
      return nil unless MEAL_PER_PERSON_CENTS.key?(kind.to_s)

      Pricing::Rates.cents_or("meal.#{kind}.per_person", MEAL_PER_PERSON_CENTS[kind.to_s])
    end

    def meal_kinds
      MEAL_PER_PERSON_CENTS.keys
    end

    def pizza_party_base_cents
      Pricing::Rates.cents_or("pizza_party.base", PIZZA_PARTY_BASE_CENTS)
    end

    def pizza_party_per_person_cents
      Pricing::Rates.cents_or("pizza_party.per_person", PIZZA_PARTY_PER_PERSON_CENTS)
    end

    # Barème d'un espace pour une période, tarif semaine ou week-end.
    # Retourne nil si l'espace ou la période n'existe pas au catalogue.
    def hall_rate_cents(kind, period, weekend: false)
      period = HALF_DAY_PRICED_AS if period.to_s == HALF_DAY_PERIOD
      # Un espace sans grille week-end retombe sur son tarif semaine (parité
      # avec le comportement historique de PricingModel).
      weekend  = weekend && HALL_RATES_WEEKEND.key?(kind.to_s)
      table    = weekend ? HALL_RATES_WEEKEND : HALL_RATES
      fallback = table.dig(kind.to_s, period.to_s)
      return nil if fallback.nil?

      Pricing::Rates.cents_or(hall_key(kind, period, weekend: weekend), fallback)
    end

    # Montant d'un forfait multi-jours (« deux_jours », « cinq_jours »,
    # « forfait_weekend »), table `rates` d'abord comme le reste de la façade.
    # Retourne nil quand le forfait n'existe pas pour cet espace / cette grille.
    def hall_package_cents(kind, package, weekend: false)
      table    = weekend ? HALL_PACKAGES_WEEKEND : HALL_PACKAGES
      fallback = table.dig(kind.to_s, package.to_s)
      return nil if fallback.nil?

      Pricing::Rates.cents_or(hall_key(kind, package, weekend: weekend), fallback)
    end

    # « Forfait soir » du site : le supplément qui prolonge une journée jusqu'à
    # 23 h. Dérivé du barème plutôt que stocké — il vaut exactement l'écart entre
    # « journée + soirée » et « journée » (0 pour la cuisine pro).
    def hall_evening_supplement_cents(kind, weekend: false)
      day  = hall_rate_cents(kind, "journee", weekend: weekend)
      both = hall_rate_cents(kind, "journee_et_soiree", weekend: weekend)
      return 0 if day.nil? || both.nil?

      [both - day, 0].max
    end

    # true si l'espace existe au catalogue (semaine — référence structurelle).
    def hall_kind?(kind)
      HALL_RATES.key?(kind.to_s)
    end

    def hall_key(kind, period, weekend: false)
      "#{weekend ? 'hall_weekend' : 'hall'}.#{kind}.#{period}"
    end

    def lodging_rate(name)
      base = LODGING_RATES[name]
      return nil if base.nil?

      slug = lodging_key(name)
      Pricing::LodgingRate.new(
        name: base.name,
        first_night_cents: Pricing::Rates.cents_or("lodging.#{slug}.first_night",
                                                   base.first_night_cents),
        extra_night_cents: Pricing::Rates.cents_or("lodging.#{slug}.extra_night",
                                                   base.extra_night_cents),
        named_packages: base.named_packages.to_h { |nights, package|
          [nights, package.merge(
            amount_cents: Pricing::Rates.cents_or("lodging.#{slug}.package_#{nights}",
                                                  package[:amount_cents])
          )]
        }
      )
    end

    # Une brique du barème d'un gîte, table `rates` d'abord (donc Paramètres >
    # Tarifs), constante du site en repli. nil quand le gîte n'est pas au site
    # (Tiny house) ou quand la brique n'existe pas.
    def lodging_brick_cents(name, brick)
      fallback = LODGING_SITE_RATES.dig(name.to_s, brick.to_s)
      return nil if fallback.nil?

      Pricing::Rates.cents_or(lodging_brick_key(name, brick), fallback)
    end

    def lodging_brick_key(name, brick)
      "lodging.#{lodging_key(name)}.#{brick}"
    end

    # true si ce gîte suit le barème du site (les trois gîtes, pas la Tiny house).
    def site_lodging?(name) = LODGING_SITE_RATES.key?(name.to_s)

    # « dès X €/nuit » des cartes et de la grille (décision 4) : la nuit en
    # SEMAINE du site, plus jamais l'ancien `extra_night_cents`. Repli sur la
    # formule pour un hébergement hors site (Tiny house).
    def lodging_from_night_cents(name)
      site = lodging_brick_cents(name, "weeknight")
      return site if site

      lodging_rate(name)&.extra_night_cents
    end

    # Prix d'un hamac (RentalItem) pour une nuit. Tarif paramétré d'abord, puis
    # lookup RentalItem, puis fallback sur HAMAC_FALLBACK_CENTS.
    def hamac_rate(kind)
      configured = Pricing::Rates.cents("hamac.#{kind}")
      return configured if configured

      db_name = HAMAC_RENTAL_ITEM_NAMES.fetch(kind.to_s, "Hamac simple")
      RentalItem.find_by(name: db_name)&.price_cents || HAMAC_FALLBACK_CENTS[kind.to_s]
    end

    # Clé `rates` d'un type de draps.
    def linen_rate_key(kind) = "linen.#{kind}"

    # Prix d'un jeu de draps, par LIT (pas par nuit). Tarif paramétré d'abord
    # (Paramètres > Tarifs), repli sur le catalogue ensuite.
    def linen_rate(kind)
      Pricing::Rates.cents(linen_rate_key(kind)) || LINEN_FALLBACK_CENTS[kind.to_s]
    end

    def linen_label(kind) = LINEN_LABELS[kind.to_s] || kind.to_s.tr("_", " ").capitalize

    # Ce gîte inclut-il la brouette de bûches ? (décision 6)
    def firewood_included?(lodging_name)
      LODGINGS_WITH_FIREWOOD.include?(lodging_name.to_s)
    end
  end
end
