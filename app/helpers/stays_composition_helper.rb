module StaysCompositionHelper
  # (Fiche client.) Ce qui compose un séjour, en mots, un par type présent et
  # dans un ordre fixe. La liste des séjours utilise, elle,
  # `stay_composition_slots` plus bas (emplacements fixes).
  #
  # PERFORMANCE : ne déclenche AUCUNE requête. S'appuie sur les associations
  # préchargées par `CustomersController#show` (stay_items→bookable,
  # space_reservations→space, experience_bookings). Tout le filtrage se fait en
  # mémoire Ruby — pas de N+1 dans la liste des séjours.
  def stay_composition_labels(stay)
    {
      "Hébergement" => stay_has_lodging?(stay),
      "Salle" => stay_has_hall?(stay),
      "Cuisine" => stay_has_kitchen?(stay),
      "Van" => stay_has_van?(stay),
      "Tente" => stay_has_tent?(stay),
      "Hamac" => stay_has_hamac?(stay),
      "Terrasse" => stay_has_terrace?(stay),
      "Activité" => stay_has_activity?(stay)
    }.select { |_label, present| present }.keys
  end

  # La même composition en SIX emplacements fixes, pour la liste des séjours
  # (Michael, 2026-07-26) : les colonnes restent alignées d'une ligne à l'autre
  # et se lisent d'un coup d'œil. « Bivouac » couvre tente, hamac et terrasse.
  # Aucun accès à la base, comme ci-dessus.
  def stay_composition_slots(stay)
    {
      lodging: stay_has_lodging?(stay),
      outdoor: stay_has_tent?(stay) || stay_has_hamac?(stay) || stay_has_terrace?(stay),
      van: stay_has_van?(stay),
      hall: stay_has_hall?(stay),
      kitchen: stay_has_kitchen?(stay),
      activity: stay_has_activity?(stay)
    }.select { |_slot, present| present }.keys
  end

  # Libellé de la ou des nuits couvertes par un réservable plein air (camping /
  # van), fenêtre `[from, to)`. Sert à distinguer les PLAGES d'un même séjour
  # quand le camping/van varie d'une nuit à l'autre (grille par nuit, Michael
  # 2026-07-20) : « Nuit du 12 août » ou « Du 12 au 14 août ». nil si pas de dates.
  def outdoor_nights_label(booking)
    from = booking.try(:from_date)
    to   = booking.try(:to_date)
    return nil if from.blank? || to.blank?
    last = to - 1
    return "Nuit du #{l(from, format: :long)}" if last <= from
    "Du #{l(from, format: :long)} au #{l(last, format: :long)}"
  end

  private

  # StayItems du type polymorphe demandé (les soft-deleted sont déjà exclus par
  # le default_scope au moment du préchargement).
  def stay_items_of(stay, bookable_type)
    stay.stay_items.select { |item| item.bookable_type == bookable_type }
  end

  def stay_has_lodging?(stay)
    stay_items_of(stay, "Booking").any?
  end

  def stay_has_van?(stay)
    stay_items_of(stay, "VanBooking").any?
  end

  # Camping = tente. Un `CampingBooking` peut aussi être une TERRASSE (kind
  # "terrasse", décision Michael 2026-07-20) : on distingue par `kind`.
  def stay_has_tent?(stay)
    stay_items_of(stay, "CampingBooking").any? { |i| i.bookable&.kind != "terrasse" }
  end

  # Hamac = location persistée sur le séjour (issue #138).
  def stay_has_hamac?(stay)
    stay_items_of(stay, "HamacBooking").any?
  end

  # Terrasse = occupation de jour (kind "terrasse") — icône dédiée 🪑.
  def stay_has_terrace?(stay)
    stay_items_of(stay, "CampingBooking").any? { |i| i.bookable&.kind == "terrasse" }
  end

  # Activité = au moins un ExperienceBooking ACTIF (ni annulé, ni refusé — même
  # définition que le scope `ExperienceBooking.active`, appliquée en mémoire pour
  # rester sans requête sur une association préchargée).
  def stay_has_activity?(stay)
    stay.experience_bookings.any? { |eb| !(eb.cancelled? || eb.refused?) }
  end

  # Tous les espaces occupés par les SpaceBooking du séjour.
  def stay_spaces(stay)
    stay_items_of(stay, "SpaceBooking")
      .filter_map(&:bookable)
      .flat_map(&:space_reservations)
      .filter_map(&:space)
  end

  # Distinction salle vs cuisine par MOTIF sur code + nom (les codes réels de prod
  # — « Cuisine », « Grande salle », « Coworking », « Bois », « OUEST »… — varient
  # et ne suivent pas les codes des seeds : on résout par pattern, pas par liste
  # figée). Un espace « Cuisine » → 🍳 ; tout le reste (salles, coworking, bois,
  # pâtures/extérieur) → icône salle générique 🏛️.
  KITCHEN_SPACE_PATTERN = /cuisine/i

  def kitchen_space?(space)
    "#{space.code} #{space.name}".match?(KITCHEN_SPACE_PATTERN)
  end

  def stay_has_kitchen?(stay)
    stay_spaces(stay).any? { |space| kitchen_space?(space) }
  end

  def stay_has_hall?(stay)
    stay_spaces(stay).any? { |space| !kitchen_space?(space) }
  end
end
