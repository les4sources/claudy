# Moteur de pricing de la tranche 2 (PRD §3.2, Q2/Q3, AC-T2-12 → AC-T2-17).
#
# Service pur, sans table : prend un `stay_draft` (objet répondant au contrat
# ci-dessous) et retourne un devis structuré — breakdown ligne par ligne TVAC,
# total et acompte. Le même breakdown alimente l'UI temps-réel ET le récap email
# (source unique, AC-T2-17).
#
# Tous les montants sont en cents et TVAC ("pas de TVA en plus").
#
# Contrat de stay_draft (duck-typed — peut être un PORO, un Struct ou un Stay) :
#   - #lodging        => Lodging | nil (porte un name canonique)
#   - #nights         => Integer (nb de nuits)
#   - #dogs_count     => Integer (nb de chiens demandés ; plafonné à 1 en flow auto)
#   - #campings       => [ { kind: "tente"|"hamac", people: Integer, nights: Integer }, ... ]
#   - #vans           => [ { nights: Integer }, ... ] (ou Integer count via #vans_count)
#   - #halls          => [ { kind: "grande_salle"|..., days: Integer }, ... ]
#   - #meals          => [ { kind: "repas"|"petit_dejeuner"|"trio"|"buffet_vege"|"buffet_viande"|"apero", people: Integer }, ... ]
#   - #pizza_parties  => [ { people: Integer }, ... ]
# Toute méthode absente est traitée comme vide / zéro — le draft minimal n'a
# besoin que de #lodging + #nights.
class PricingModel
  # `category` (epic #55, Phase 1) tague la nature de la ligne (ex : `:experience`)
  # pour permettre au devis d'isoler les activités du reste. `to_h` reste
  # INCHANGÉ ({label:, amount_cents:}) — l'UI et l'email le consomment tel quel.
  Line = Struct.new(:label, :amount_cents, :category, keyword_init: true) do
    def to_h
      { label: label, amount_cents: amount_cents }
    end
  end

  # `experiences_cents` (epic #55, Phase 1) : part des activités dans le total.
  # `total_cents` reste le total COMPLET (activités comprises) pour l'affichage
  # funnel ; `total_excluding_experiences_cents` en retire les activités —
  # c'est cette base qui pilote l'acompte et le montant persisté du Stay tant
  # que les activités ne sont pas encore réservées (phases suivantes).
  Quote = Struct.new(:lines, :total_cents, :deposit_cents, :deposit_rate,
                     :experiences_cents, keyword_init: true) do
    def total_excluding_experiences_cents
      total_cents.to_i - experiences_cents.to_i
    end

    # Part des ESPACES (salles / cuisine pro) dans le total (epic #66, Phase 2).
    # Permet de ventiler proprement le devis entre le `Booking` d'hébergement et
    # le `SpaceBooking` d'espaces SANS jamais double-compter : l'hébergement porte
    # `lodging_bundle_cents`, les espaces `spaces_cents`, la somme reste
    # `total_excluding_experiences_cents`.
    def spaces_cents
      category_cents(:space)
    end

    # Parts camping / van / repas (epic #66, Phase 3). Chacune est extraite du
    # devis pour être portée par son propre modèle persisté (`CampingBooking`,
    # `VanBooking`, `MealOrder`) côté canal admin — sans jamais double-compter.
    def camping_cents = category_cents(:camping)
    def van_cents     = category_cents(:van)
    def meals_cents   = category_cents(:meal)
    # Terrasse (ADMIN uniquement, décision Michael 2026-07-20) : part datée à la
    # journée, portée par des `CampingBooking` de `kind: "terrasse"`.
    def terrace_cents = category_cents(:terrace)
    # Hamacs (issue #138) : part extraite du devis pour être portée par les
    # `HamacBooking` persistés — dans TOUS les canaux, comme camping/van.
    def hamac_cents   = category_cents(:hamac)
    # Draps (epic #260, phase 2) : part extraite du devis pour être portée par
    # les `LinenOrder` persistés — comme les repas, sans occupation calendrier.
    def linen_cents   = category_cents(:linen)

    # Hébergement d'appoint (tiny house en plus du gîte, Michael 2026-12-22) :
    # part portée par son propre `Booking`.
    def extra_lodging_cents = category_cents(:extra_lodging)

    # Base hébergement/camping/repas = total hors activités ET hors espaces.
    # INCHANGÉ pour préserver EXACTEMENT le canal public (funnel) : côté public,
    # camping/van/repas restent devis-only et noyés dans le prix du `Booking`.
    def lodging_bundle_cents
      total_excluding_experiences_cents - spaces_cents
    end

    # Hébergement PUR (epic #66, Phase 3) = bundle MOINS camping/van/repas. C'est
    # la part que porte le `Booking` d'hébergement dans le canal ADMIN, où
    # camping/van/repas vivent sur leurs propres modèles. Invariant admin :
    #   lodging_only + spaces + camping + van + meals == total_excluding_experiences.
    def lodging_only_cents
      lodging_bundle_cents - camping_cents - van_cents - meals_cents - terrace_cents -
        hamac_cents - linen_cents - extra_lodging_cents
    end

    def category_cents(category)
      lines.select { |line| line.category == category }.sum(&:amount_cents)
    end

    def breakdown
      lines.map(&:to_h)
    end

    def to_h
      { lines: breakdown,
        total_cents: total_cents,
        deposit_cents: deposit_cents,
        deposit_rate: deposit_rate }
    end
  end

  # API publique (AC-T2-12). Retourne un Quote.
  def self.quote(stay_draft, deposit_rate: Pricing::Catalog.default_deposit_rate)
    new(stay_draft, deposit_rate: deposit_rate).quote
  end

  def initialize(stay_draft, deposit_rate: Pricing::Catalog.default_deposit_rate)
    @draft = stay_draft
    @deposit_rate = deposit_rate
  end

  def quote
    lines = []
    lines.concat(lodging_lines)
    lines.concat(extra_lodging_lines)
    lines.concat(camping_lines)
    lines.concat(van_lines)
    lines.concat(hamac_lines)
    lines.concat(linen_lines)
    lines.concat(experience_lines)
    lines.concat(space_lines)
    lines.concat(meal_lines)
    lines.concat(terrace_lines)
    lines.concat(pizza_party_lines)
    lines.concat(dog_lines)

    total = lines.sum(&:amount_cents)
    # Les activités sont exclues de l'assiette de l'acompte (epic #55, Phase 1) :
    # on ne demande pas d'acompte sur des activités pas encore confirmées par
    # l'équipe. L'acompte porte donc sur le total HORS activités.
    experiences = lines.select { |line| line.category == :experience }.sum(&:amount_cents)
    deposit = ((total - experiences) * @deposit_rate).round

    Quote.new(lines: lines, total_cents: total,
              experiences_cents: experiences,
              deposit_cents: deposit, deposit_rate: @deposit_rate)
  end

  # Les nuits de vendredi ou de samedi réservées SEULES dans un gîte du site,
  # sans l'autre nuit du même week-end (toute l'année, Michael 2026-12-26). C'est
  # une règle de VENTE, pas de barème : une exception acceptée par l'équipe garde
  # son prix à l'unité en saison basse (`Pricing::LodgingSchedule`).
  def orphan_weekend_nights
    lodging_nights.flat_map do |lodging, dates|
      next [] unless Pricing::Catalog.site_lodging?(lodging.name)

      dates.compact.select do |night|
        Pricing::LodgingGrid.weekend_night?(night) &&
          dates.exclude?(Pricing::LodgingGrid.weekend_partner(night))
      end
    end
  end

  private

  # --- La totale (epic #260, phase 3) ----------------------------------------

  FULL_PACKAGE_SPACES_LABEL = "Les 2 salles + cuisine pro — compris dans la totale".freeze

  # La composition est-elle celle de la totale ? Détection STRUCTURELLE : on ne
  # compare pas avec le prix à l'unité pour prendre le moins cher.
  def full_package?
    return @full_package if defined?(@full_package)

    @full_package = begin
      nights = full_package_nights
      Pricing::FullPackage.applies?(
        nights: nights,
        other_lodgings: lodging_nights.keys.any? { |l| l.name != Pricing::FullPackage::LODGING_NAME },
        stay_days: stay_days,
        occupied_spaces: occupied_space_days
      )
    end
  end

  def full_package_nights
    lodging_nights.find { |lodging, _| lodging.name == Pricing::FullPackage::LODGING_NAME }&.last.to_a
  end

  # La fenêtre du séjour, départ INCLUS — c'est celle des espaces (epic #234).
  def stay_days
    @stay_days ||= begin
      arrival = read(:arrival_date)
      departure = read(:departure_date)
      (arrival && departure && departure >= arrival) ? (arrival..departure).to_a : []
    end
  end

  # { "grande_salle" => Set[dates occupées], ... } — n'importe quelle période
  # non vide compte.
  def occupied_space_days
    @occupied_space_days ||= slot_space_occupations.each_with_object(Hash.new { |h, k| h[k] = Set.new }) do |occupation, acc|
      next if occupation[:date].blank?

      acc[occupation[:key]] << occupation[:date]
    end
  end

  def full_package_lines
    quote = Pricing::FullPackage.quote(full_package_nights)
    [Line.new(label: Pricing::FullPackage.label(quote), amount_cents: quote.amount_cents)]
  end

  # --- Hébergement -----------------------------------------------------------
  #
  # Les trois gîtes du site (La Chevêche, La Hulotte, Le Grand-Duc) suivent
  # depuis l'epic #260 le barème PUBLIÉ : cinq briques datées, composées au plus
  # juste par `Pricing::LodgingSchedule`. La formule « première nuit + nuits
  # suivantes » ne sert plus qu'aux hébergements hors site (Tiny house).
  #
  # Supporte le multi-hébergement via `lodging_night_ids` (indexé par nuit), et
  # retombe sur `lodging` + `nights` pour un draft sans grille.
  def lodging_lines
    # LA TOTALE (epic #260, phase 3) : quand la composition est celle du forfait,
    # les lignes gîte ET salles disparaissent au profit d'une seule ligne. Elle
    # est portée ici, du côté hébergement, pour que la ventilation l'affecte au
    # `Booking` — les espaces gardent une ligne à 0 € qui dit pourquoi.
    return full_package_lines if full_package?

    # Chambres seules (epic #81, Phase 5) : le barème B2C est un FORFAIT par gîte
    # entier — il n'existe pas de tarif par chambre exploitable. En mode "rooms",
    # on ne facture donc AUCUN forfait d'hébergement automatique ; le total du
    # séjour vient du Prix total imposé (override, Phase 3).
    return [] if read(:rooms_mode?)

    lodging_nights.flat_map do |lodging, dates|
      if Pricing::Catalog.site_lodging?(lodging.name)
        schedule_lodging_lines(lodging, dates)
      else
        formula_lodging_lines(lodging, dates.size)
      end
    end
  end

  # { Lodging => [dates des nuits] }, dans l'ordre des nuits.
  #
  # Sans dates de séjour (draft en cours de saisie), les nuits sont ancrées sur
  # un LUNDI de référence : le barème a besoin de savoir quel jour tombe chaque
  # nuit, et « la semaine à partir du lundi » est le cas nominal du site. Le
  # devis reste donc défini et stable tant que le client n'a pas choisi ses
  # dates, puis se recalcule sur les vraies dates dès qu'il les pose.
  MONDAY_ANCHOR = Date.new(2026, 1, 5).freeze # un lundi

  def lodging_nights
    @lodging_nights ||= begin
      arrival   = read(:arrival_date)
      night_ids = Array(read(:lodging_night_ids)).map { |id| id.presence }

      pairs = if night_ids.any?(&:present?)
        night_ids.each_with_index.filter_map do |id, index|
          next if id.blank?

          [id, night_date(arrival, index)]
        end
      else
        lodging = read(:lodging)
        count   = read(:nights).to_i
        lodging.nil? || count < 1 ? [] : (0...count).map { |index| [lodging.id, night_date(arrival, index)] }
      end

      pairs.group_by(&:first).filter_map { |id, entries|
        lodging = Lodging.find_by(id: id)
        next if lodging.nil?

        [lodging, entries.map(&:last)]
      }.to_h
    end
  end

  def night_date(arrival, index)
    (arrival.presence || MONDAY_ANCHOR) + index
  end

  # Une ligne par segment du découpage le moins cher, datée et nommée.
  def schedule_lodging_lines(lodging, dates)
    Pricing::LodgingSchedule.call(lodging.name, dates).segments.map do |segment|
      Line.new(label: lodging_segment_label(lodging, segment), amount_cents: segment.amount_cents)
    end
  end

  # « La Hulotte — du lundi 5 au vendredi 9 octobre, forfait 4 nuits »
  # « La Chevêche — nuit du jeudi 15 octobre »
  def lodging_segment_label(lodging, segment)
    if segment.single_night?
      "#{lodging.name} — nuit du #{I18n.l(segment.from, format: :long)}"
    else
      brick = Pricing::Catalog::LODGING_BRICK_LABELS[segment.brick] || segment.brick
      "#{lodging.name} — du #{I18n.l(segment.from, format: :long)} " \
        "au #{I18n.l(segment.to + 1, format: :long)}, #{brick}"
    end
  end

  # Hébergements hors barème du site (Tiny house) : la formule d'origine.
  def formula_lodging_lines(lodging, night_count)
    return [] if night_count < 1

    rate = Pricing::Catalog.lodging_rate(lodging.name)
    return [] if rate.nil?

    quote = rate.quote_for(night_count)
    [Line.new(label: quote[:label], amount_cents: quote[:amount_cents])]
  end

  # Hébergement d'appoint, toutes les nuits du séjour, à sa formule à la nuit.
  def extra_lodging_lines
    lodging = read(:extra_lodging)
    return [] if lodging.nil?

    formula_lodging_lines(lodging, read(:nights).to_i).each { |line| line.category = :extra_lodging }
  end

  # --- Camping / bivouac : €/pers/nuit ---
  def camping_lines
    Array(read(:campings)).filter_map do |entry|
      unit = Pricing::Catalog.camping_per_person_night_cents(entry[:kind])
      next if unit.nil?
      people = entry[:people].to_i
      nights = entry[:nights].to_i
      next if people < 1 || nights < 1
      Line.new(label: "Camping #{entry[:kind]} — #{people} pers × #{nights} nuit(s)",
               amount_cents: unit * people * nights, category: :camping)
    end
  end

  # --- Van / camping-car : forfait/nuit/véhicule ---
  def van_lines
    vans = Array(read(:vans))
    if vans.empty? && read(:vans_count).to_i.positive?
      vans = Array.new(read(:vans_count).to_i) { { nights: read(:nights).to_i } }
    end
    vans.filter_map do |entry|
      nights = entry[:nights].to_i
      next if nights < 1
      Line.new(label: "Van / camping-car — #{nights} nuit(s)",
               amount_cents: Pricing::Catalog.van_per_night_cents * nights, category: :van)
    end
  end

  # --- Salles & cuisine pro : forfait par ligne {kind, date, period} ---
  PERIOD_LABELS = {
    "journee"           => "journée",
    "demi_journee"      => "demi-journée",
    "soiree"            => "soirée",
    "journee_et_soiree" => "journée + soirée"
  }.freeze

  SPACE_NAMES = {
    "grande_salle" => "Grande Salle",
    "petite_salle" => "Petite Salle",
    "cuisine_pro"  => "Cuisine professionnelle",
    "deux_salles"  => "Les 2 salles (duo)"
  }.freeze

  # Libellés des forfaits multi-jours du site (epic #234 phase 2).
  PACKAGE_LABELS = {
    "deux_jours"      => "forfait 2 jours",
    "cinq_jours"      => "forfait 5 jours",
    "forfait_weekend" => "forfait week-end (ven 18h30 → dim soir)"
  }.freeze

  # --- Espaces (salles / cuisine pro) : deux canaux ---
  #
  #   1. les lignes ponctuelles `halls` (kind + date + période), qui ne servent
  #      plus qu'à un séjour SANS dates : tarif semaine à l'unité, remise duo
  #      par (date, période), aucun forfait — comportement historique intact ;
  #   2. la grille datée `space_slots`, qui porte le barème du site depuis
  #      l'epic #234 : grille semaine / week-end, remise duo et forfaits
  #      multi-jours au moins cher.
  #
  # La REMISE DUO (décision Michael 2026-07-20) remplace la paire Grande +
  # Petite salle du MÊME jour et de la MÊME période par « Les 2 salles » au
  # tarif duo. Périodes différentes le même jour → pas de duo, somme normale.
  # Vaut au funnel public comme en admin (même moteur, décision figée).
  DUO_KEYS = %w[grande_salle petite_salle].freeze

  def space_lines
    # LA TOTALE (epic #260, phase 3) : les salles et la cuisine sont comprises
    # dans le forfait. La ligne reste, à 0 €, pour que personne ne croie qu'on
    # les a oubliées — et pour que la ventilation donne 0 € au `SpaceBooking`.
    return [Line.new(label: FULL_PACKAGE_SPACES_LABEL, amount_cents: 0, category: :space)] if full_package?

    combine_duo(hall_space_entries) + slot_space_lines
  end

  # Entrées ponctuelles `halls` ({kind, date, period}). Tarif SEMAINE (comme
  # historiquement — pas de logique week-end ni de forfait sur ce canal
  # ponctuel, réservé aux séjours sans dates ; epic #234 phase 2, dernier AC).
  def hall_space_entries
    Array(read(:halls)).filter_map do |entry|
      key = entry[:kind].to_s
      next unless Pricing::Catalog.hall_kind?(key)
      period = entry[:period].to_s
      unit   = Pricing::Catalog.hall_rate_cents(key, period)
      next if unit.nil?
      date = parse_space_date(entry[:date])
      date_label = date&.strftime("%-d/%m")
      next if date_label.nil?
      period_label = PERIOD_LABELS[period] || period
      { key: key, date: date, period: period, weekend: false,
        position_label: date_label,
        label: "#{humanize(key)} — #{date_label}, #{period_label}",
        amount_cents: unit }
    end
  end

  # --- Grille JOUR-par-JOUR `space_slots` (epic #234) ---
  #
  # Phase 1 a posé la fenêtre [arrivée, départ], départ INCLUS : l'index de
  # `space_slots` est un index de JOUR (0 = jour d'arrivée).
  #
  # Phase 2 pose le barème : la grille semaine / week-end du site
  # (`Pricing::HallGrid`), la remise duo « Les deux salles » et les forfaits
  # multi-jours retenus au moins cher (`Pricing::HallSchedule`).
  def slot_space_lines
    dated, undated = slot_space_occupations.partition { |o| o[:date].present? }

    # Décision 6 : Grande + Petite le même jour et la même période valent la
    # colonne « Les deux salles » des mêmes grilles, forfaits compris. On garde
    # toutefois le moins cher des deux découpages (décision 5) : fusionner un
    # jour isolé en duo peut casser un forfait plus avantageux sur l'autre salle.
    lines = [merge_duo_occupations(dated), dated]
      .map { |set| package_lines_for(set) }
      .min_by { |candidate| candidate.sum(&:amount_cents) }

    lines.to_a + undated_slot_lines(undated)
  end

  # Occupations normalisées de la grille : {key, date, period}, une par case
  # cochée. Les dates viennent de la fenêtre du séjour, départ inclus.
  def slot_space_occupations
    slots = read(:space_slots)
    return [] if slots.blank?

    arrival   = read(:arrival_date)
    departure = read(:departure_date)
    stay_dates = (arrival && departure && departure >= arrival) ? (arrival..departure).to_a : []

    slots.flat_map do |space_key, periods|
      key = space_key.to_s
      next [] unless Pricing::Catalog.hall_kind?(key)

      Array(periods).each_with_index.filter_map do |period, day_idx|
        next if period.blank?
        { key: key, date: stay_dates[day_idx], period: period.to_s, day_index: day_idx }
      end
    end
  end

  # Remplace chaque paire Grande + Petite du MÊME (jour, période) par une seule
  # occupation « deux_salles ». Le reste passe inchangé.
  def merge_duo_occupations(occupations)
    groups = occupations.group_by { |o| [o[:date], o[:period]] }

    occupations.filter_map do |occupation|
      keys = groups[[occupation[:date], occupation[:period]]].map { |o| o[:key] }
      next occupation unless DUO_KEYS.all? { |k| keys.include?(k) } && DUO_KEYS.include?(occupation[:key])
      next nil unless occupation[:key] == DUO_KEYS.first

      occupation.merge(key: "deux_salles")
    end
  end

  # Un espace à la fois : le découpage le moins cher, puis une ligne par segment.
  def package_lines_for(occupations)
    occupations.group_by { |o| o[:key] }.flat_map do |key, days|
      Pricing::HallSchedule.segments_for(key, days).map do |segment|
        Line.new(label: segment_label(segment), amount_cents: segment.amount_cents,
                 category: :space)
      end
    end
  end

  # Grille cochée sur un séjour SANS dates : tarif semaine à l'unité, comme
  # avant l'epic #234 — aucun forfait ne peut s'appliquer sans calendrier.
  def undated_slot_lines(occupations)
    occupations.filter_map do |occupation|
      unit = Pricing::Catalog.hall_rate_cents(occupation[:key], occupation[:period])
      next if unit.nil?

      name         = SPACE_NAMES[occupation[:key]] || humanize(occupation[:key])
      period_label = PERIOD_LABELS[occupation[:period]] || occupation[:period]
      Line.new(label: "#{name} — jour #{occupation[:day_index] + 1}, #{period_label}",
               amount_cents: unit, category: :space)
    end
  end

  def segment_label(segment)
    name = SPACE_NAMES[segment.key] || humanize(segment.key)
    return "#{name} — #{I18n.l(segment.from, format: :long)}, " \
           "#{PERIOD_LABELS[segment.period] || segment.period}" if segment.single_day?

    "#{name} — #{date_range_label(segment.from, segment.to)}, " \
      "#{PACKAGE_LABELS[segment.package]}#{evenings_suffix(segment.evenings)}"
  end

  def evenings_suffix(count)
    return "" if count.to_i.zero?

    " + #{count} soirée#{'s' if count > 1}"
  end

  # « du lundi 8 au vendredi 12 juin » quand la plage tient dans un mois.
  def date_range_label(from, to)
    days   = I18n.t("date.day_names")
    months = I18n.t("date.month_names")
    if from.year == to.year && from.month == to.month
      "du #{days[from.wday]} #{from.day} au #{days[to.wday]} #{to.day} #{months[to.month]}"
    else
      "du #{I18n.l(from, format: :long)} au #{I18n.l(to, format: :long)}"
    end
  end

  # Combine les entrées ponctuelles `halls` : chaque paire Grande + Petite salle
  # sur le MÊME (date, période) → une ligne duo. Le reste passe inchangé. On
  # apparie au plus UNE grande avec UNE petite par groupe.
  def combine_duo(entries)
    duo_groups = entries
      .select { |e| e[:date] && DUO_KEYS.include?(e[:key]) }
      .group_by { |e| [e[:date], e[:period]] }
      .select { |_, es| es.map { |e| e[:key] }.uniq.sort == DUO_KEYS.sort }

    # Le duo n'emprunte le tarif week-end que si les DEUX salles étaient
    # week-end (cas propre de la grille un ven/sam) ; sinon tarif semaine.
    group_weekend = duo_groups.transform_values { |es| es.all? { |e| e[:weekend] } }

    consumed = Hash.new { |h, k| h[k] = { "grande_salle" => false, "petite_salle" => false } }
    emitted  = {}

    entries.filter_map do |e|
      gid = [e[:date], e[:period]]
      if e[:date] && DUO_KEYS.include?(e[:key]) && duo_groups.key?(gid) && !consumed[gid][e[:key]]
        consumed[gid][e[:key]] = true
        next nil if emitted[gid]
        emitted[gid] = true
        duo_line(e, group_weekend[gid])
      else
        Line.new(label: e[:label], amount_cents: e[:amount_cents], category: :space)
      end
    end
  end

  def duo_line(entry, weekend)
    unit = Pricing::Catalog.hall_rate_cents("deux_salles", entry[:period], weekend: weekend)
    period_label = PERIOD_LABELS[entry[:period]] || entry[:period]
    Line.new(label: "Les 2 salles (duo) — #{entry[:position_label]}, #{period_label}",
             amount_cents: unit, category: :space)
  end

  def parse_space_date(value)
    return value if value.is_a?(Date)
    Date.parse(value.to_s)
  rescue ArgumentError, TypeError
    nil
  end

  # --- Repas : €/pers ---
  def meal_lines
    Array(read(:meals)).filter_map do |entry|
      unit = Pricing::Catalog.meal_per_person_cents(entry[:kind])
      next if unit.nil?
      people = entry[:people].to_i
      next if people < 1
      Line.new(label: "#{MealOrder.label_for(entry[:kind])} — #{people} pers",
               amount_cents: unit * people, category: :meal)
    end
  end

  # --- Terrasse : forfait €/pers/JOUR, une ligne par jour d'occupation ---
  # ADMIN uniquement (décision Michael 2026-07-20). Chaque entrée `{date, people}`
  # devient une ligne `category: :terrace`. Le funnel public ne porte jamais cette
  # clé (non permise dans le contrôleur public) → aucune ligne côté public.
  def terrace_lines
    Array(read(:terrasses)).filter_map do |entry|
      entry  = entry.symbolize_keys if entry.respond_to?(:symbolize_keys)
      people = entry[:people].to_i
      next if people < 1
      date_label = begin
        Date.parse(entry[:date].to_s).strftime("%-d/%m")
      rescue ArgumentError, TypeError
        nil
      end
      label = date_label ? "Terrasse — #{date_label}, #{people} pers" : "Terrasse — #{people} pers"
      Line.new(label: label,
               amount_cents: Pricing::Catalog.terrace_per_person_day_cents * people,
               category: :terrace)
    end
  end

  # --- Hamacs (RentalItem, mai-octobre) : forfait/nuit/unité ---
  # entry[:nights] override le total du séjour pour les entrées per-nuit (backward compat).
  def hamac_lines
    stay_nights = read(:nights).to_i
    Array(read(:hamacs)).filter_map do |entry|
      count = entry[:count].to_i
      next if count < 1
      nights = (entry[:nights] || stay_nights).to_i
      next if nights < 1
      rate = Pricing::Catalog.hamac_rate(entry[:kind])
      next if rate.nil?
      label = entry[:kind].to_s == "double" ? "Hamac double" : "Hamac simple"
      Line.new(label: "#{label} × #{count} — #{nights} nuit(s)",
               amount_cents: rate * count * nights, category: :hamac)
    end
  end

  # --- Draps (epic #260, phase 2) : forfait par LIT, jamais par nuit ---
  # Le site vend 10 € le lit simple et 20 € le lit double. Une ligne par type de
  # lit demandé ; un type à zéro ne produit aucune ligne.
  def linen_lines
    Array(read(:linens)).filter_map do |entry|
      entry = entry.symbolize_keys if entry.respond_to?(:symbolize_keys)
      kind  = entry[:kind].to_s
      next unless LinenOrder::KINDS.include?(kind)

      count = entry[:count].to_i
      next if count < 1

      rate = Pricing::Catalog.linen_rate(kind)
      next if rate.nil?

      included = read(:linen_included)
      Line.new(label: "#{Pricing::Catalog.linen_label(kind)} × #{count}#{' (compris)' if included}",
               amount_cents: included ? 0 : rate.to_i * count, category: :linen)
    end
  end

  # --- Expériences (Experience) : forfait fixe + €/pers ---
  # Le calcul vit dans `Pricing::ExperienceLine` (source de vérité unique,
  # epic #55). Les lignes sont taguées `category: :experience` pour que le
  # devis puisse les isoler de l'assiette de l'acompte.
  def experience_lines
    Array(read(:experiences)).filter_map do |entry|
      exp = Experience.find_by(id: entry[:id])
      next if exp.nil?
      participants = entry[:participants].to_i
      next if participants < 1
      amount = Pricing::ExperienceLine.amount_cents(exp, participants: participants)
      next if amount < 1
      label_parts = [exp.name, "#{participants} pers"]
      Line.new(label: label_parts.join(" — "), amount_cents: amount, category: :experience)
    end
  end

  # --- Pizza Party : forfait + €/pers ---
  def pizza_party_lines
    Array(read(:pizza_parties)).filter_map do |entry|
      people = entry[:people].to_i
      amount = Pricing::Catalog.pizza_party_base_cents +
               Pricing::Catalog.pizza_party_per_person_cents * people
      Line.new(label: "Pizza Party — allumage + #{people} pers",
               amount_cents: amount)
    end
  end

  # --- Supplément chien : 50 €/séjour, plafonné à UN chien en flow auto (Q2) ---
  def dog_lines
    dogs = read(:dogs_count).to_i
    return [] if dogs < 1
    # Le flow auto ne facture qu'un seul chien, quel que soit le nombre demandé
    # (multi-chiens = hors flow, traité manuellement par Malau — AC-T2-09b/15).
    [Line.new(label: "Supplément chien", amount_cents: Pricing::Catalog.dog_supplement_cents)]
  end

  def read(method)
    @draft.respond_to?(method) ? @draft.public_send(method) : nil
  end

  def humanize(key)
    key.to_s.tr("_", " ").capitalize
  end
end
