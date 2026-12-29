module Rates
  # Matérialise TOUTES les valeurs de `Pricing::Catalog` dans la table `rates`
  # (issue #124). Idempotent : relancer ne crée pas de doublon et n'écrase pas
  # un montant déjà édité par l'équipe — sauf en mode `force: true`.
  #
  # Le seed n'invente aucun prix : à l'issue d'un run, chaque clé porte
  # exactement le montant du catalogue, donc aucun devis ne change.
  class SeedFromCatalog
    Result = Struct.new(:created, :updated, :unchanged, :skipped, keyword_init: true) do
      def total = created + updated + unchanged + skipped

      def to_s
        "#{total} tarifs — #{created} créés, #{updated} mis à jour, " \
          "#{unchanged} inchangés, #{skipped} conservés (édités en base)"
      end
    end

    def initialize(force: false)
      @force = force
    end

    def run
      result = Result.new(created: 0, updated: 0, unchanged: 0, skipped: 0)

      entries.each do |entry|
        rate = Rate.find_by(key: entry[:key])

        if rate.nil?
          Rate.create!(entry)
          result.created += 1
        elsif rate.amount_cents == entry[:amount_cents]
          rate.update!(label: entry[:label], unit: entry[:unit])
          result.unchanged += 1
        elsif @force
          rate.update!(entry)
          result.updated += 1
        else
          result.skipped += 1
        end
      end

      Pricing::Rates.reset!
      result
    end

    # Toutes les entrées du catalogue, à plat.
    def entries
      lodging_entries + full_package_entries + linen_entries + hall_entries + outdoor_entries + meal_entries +
        coworking_entries + event_entries + activity_entries + mileage_entries +
        misc_entries
    end

    private

    def entry(key, amount_cents, label, unit: "cents")
      { key: key, amount_cents: amount_cents, label: label, unit: unit }
    end

    # Les trois gîtes du site portent les CINQ BRIQUES du barème publié (epic
    # #260) ; la Tiny house, absente du site, garde sa formule « première nuit +
    # nuits suivantes ». Les deux jeux de clés ne se recouvrent pas.
    def lodging_entries
      site_lodging_entries + formula_lodging_entries
    end

    def site_lodging_entries
      Pricing::Catalog::LODGING_SITE_RATES.flat_map do |name, bricks|
        bricks.map do |brick, amount_cents|
          entry(Pricing::Catalog.lodging_brick_key(name, brick),
                amount_cents,
                "#{name} — #{Pricing::Catalog::LODGING_BRICK_LABELS.fetch(brick, brick)}")
        end
      end
    end

    def formula_lodging_entries
      Pricing::Catalog::LODGING_RATES.reject { |name, _| Pricing::Catalog.site_lodging?(name) }
                                     .flat_map do |name, rate|
        slug = Pricing::Catalog.lodging_key(name)
        rows = [
          entry("lodging.#{slug}.first_night", rate.first_night_cents, "#{name} — première nuit"),
          entry("lodging.#{slug}.extra_night", rate.extra_night_cents, "#{name} — nuit suivante")
        ]
        rate.named_packages.each do |nights, package|
          rows << entry("lodging.#{slug}.package_#{nights}",
                        package[:amount_cents],
                        "#{name} — #{package[:label]} (#{nights} nuits)")
        end
        rows
      end
    end

    # Périodes ET forfaits multi-jours (epic #234 phase 2) — même préfixe de clé,
    # donc même groupe « Salles » dans Paramètres > Tarifs.
    def hall_entries
      [[Pricing::Catalog::HALL_RATES, Pricing::Catalog::HALL_PACKAGES, "hall", "semaine"],
       [Pricing::Catalog::HALL_RATES_WEEKEND, Pricing::Catalog::HALL_PACKAGES_WEEKEND,
        "hall_weekend", "week-end"]].flat_map do |periods_table, packages_table, prefix, grid_label|
        rows = periods_table.flat_map do |kind, periods|
          periods.map do |period, amount|
            entry("#{prefix}.#{kind}.#{period}", amount,
                  "#{hall_label(kind)} — #{PERIOD_LABELS.fetch(period, period)} (#{grid_label})")
          end
        end
        rows + packages_table.flat_map do |kind, packages|
          packages.map do |package, amount|
            entry("#{prefix}.#{kind}.#{package}", amount,
                  "#{hall_label(kind)} — #{PERIOD_LABELS.fetch(package, package)} (#{grid_label})")
          end
        end
      end
    end

    PERIOD_LABELS = {
      "journee"           => "journée",
      # La demi-journée lit ce même tarif (`Pricing::Catalog::HALF_DAY_PRICED_AS`).
      "soiree"            => "demi-journée / soirée",
      "journee_et_soiree" => "journée + soirée",
      "deux_jours"        => "2 jours",
      "cinq_jours"        => "5 jours",
      "forfait_weekend"   => "forfait vendredi 18h30 → dimanche soir"
    }.freeze

    HALL_LABELS = {
      "grande_salle" => "Grande Salle",
      "petite_salle" => "Petite Salle",
      "cuisine_pro"  => "Cuisine professionnelle",
      "deux_salles"  => "Les 2 salles (duo)"
    }.freeze

    def hall_label(kind) = HALL_LABELS.fetch(kind, kind.to_s.tr("_", " ").capitalize)

    def outdoor_entries
      rows = Pricing::Catalog::CAMPING_PER_PERSON_NIGHT_CENTS.map do |kind, amount|
        entry("camping.#{kind}_per_person_night", amount, "Camping #{kind} — €/pers/nuit")
      end
      rows << entry("van.per_night", Pricing::Catalog::VAN_PER_NIGHT_CENTS,
                    "Van / camping-car — €/nuit")
      rows << entry("terrace.per_person_day", Pricing::Catalog::TERRACE_PER_PERSON_DAY_CENTS,
                    "Terrasse — €/pers/jour")
      Pricing::Catalog::HAMAC_FALLBACK_CENTS.each do |kind, amount|
        rows << entry("hamac.#{kind}", amount, "Hamac #{kind} — €/nuit/unité")
      end
      rows
    end

    # Draps (epic #260, phase 2) : facturés par LIT, pas par nuit. Clé sous le
    # préfixe `linen.`, rangée dans le groupe « Hébergements » de Paramètres >
    # Tarifs — c'est une option du gîte, pas du plein air.
    def linen_entries
      Pricing::Catalog::LINEN_FALLBACK_CENTS.map do |kind, amount|
        entry(Pricing::Catalog.linen_rate_key(kind), amount,
              "#{Pricing::Catalog.linen_label(kind)} — par lit")
      end
    end

    # « La totale » (epic #260, phase 3) : quatre tarifs par nuit — deux saisons
    # × semaine / week-end. Rangés dans « Hébergements » : c'est un forfait de
    # séjour, pas un tarif de salle.
    FULL_PACKAGE_LABELS = {
      "low_season.weeknight"      => "La totale — nuit de semaine, basse saison",
      "low_season.weekend_night"  => "La totale — nuit de week-end, basse saison",
      "high_season.weeknight"     => "La totale — nuit de semaine, haute saison",
      "high_season.weekend_night" => "La totale — nuit de week-end, haute saison"
    }.freeze

    def full_package_entries
      Pricing::FullPackage::FALLBACK_CENTS.map do |key, amount|
        entry("full_package.#{key}", amount, FULL_PACKAGE_LABELS.fetch(key, key))
      end
    end

    def meal_entries
      rows = Pricing::Catalog::MEAL_PER_PERSON_CENTS.map do |kind, amount|
        entry("meal.#{kind}.per_person", amount, "#{meal_label(kind)} — €/pers")
      end
      # Pizza Party volontairement ABSENTE du seed (décision Michael 2026-07-21) :
      # gérée par l'application de la boulangerie, plus proposée dans Claudy.
      rows
    end

    # Libellés des types de cuisine : une seule source, le modèle (#219).
    def meal_label(kind) = MealOrder.label_for(kind)

    # Packs coworking (#127) — mergés en parallèle de #124, absents du seed
    # d'origine ; `Pricing::Catalog.coworking_pack_cents` lit ces clés d'abord.
    def coworking_entries
      Pricing::Catalog::COWORKING_PACKS.map do |days, amount|
        entry("coworking.pack_#{days}", amount,
              "Coworking — pack #{days} journée#{'s' if days > 1}")
      end
    end

    # Partage des recettes d'un événement (epic #245). Stockée en `percent`,
    # comme le taux d'acompte : l'écran des tarifs la rend en %, pas en euros.
    def event_entries
      [entry(Pricing::Catalog::EVENT_ORGANIZER_SHARE_KEY,
             Pricing::Catalog::EVENT_ORGANIZER_SHARE_PERCENT,
             "Événement — part des organisateurs (% après frais fixes)",
             unit: "percent")]
    end

    # Rémunération des porteurs d'activité (epic #244). Le tarif
    # horaire général, que chaque activité peut surcharger, et ce qu'une société
    # qui paie le porteur à notre place lui en reverse.
    def activity_entries
      [entry(Pricing::Catalog::ACTIVITY_CARRIER_HOURLY_KEY,
             Pricing::Catalog::ACTIVITY_CARRIER_HOURLY_CENTS,
             "Porteur d'activité — €/heure de prestation"),
       entry(Pricing::Catalog::ACTIVITY_CARRIER_PERSON_HOURLY_KEY,
             Pricing::Catalog::ACTIVITY_CARRIER_PERSON_HOURLY_CENTS,
             "Porteur payé via une société — €/heure que la société lui doit")]
    end

    # Indemnité kilométrique des notes de mission (epic #241, phase 2).
    def mileage_entries
      [entry(Pricing::Catalog::MILEAGE_PER_KM_KEY,
             Pricing::Catalog::MILEAGE_PER_KM_CENTS,
             "Note de mission — indemnité par kilomètre")]
    end

    def misc_entries
      [
        entry("dog.supplement", Pricing::Catalog::DOG_SUPPLEMENT_CENTS,
              "Supplément chien — par séjour"),
        entry("deposit.default_rate",
              (Pricing::Catalog::DEFAULT_DEPOSIT_RATE * 100).round,
              "Acompte par défaut (% du total hors activités)",
              unit: "percent")
      ]
    end
  end
end
