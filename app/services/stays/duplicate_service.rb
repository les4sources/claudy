module Stays
  # Duplication de séjour (epic #81, Phase 7).
  #
  # CHOIX D'ARCHITECTURE — pas de clone DB instantané. La duplication NE crée
  # RIEN en base : elle renvoie un `Reservations::Draft` prérempli depuis le
  # séjour source, destiné à alimenter le formulaire NEW. L'admin choisit de
  # NOUVELLES dates puis soumet — c'est la création normale (`Reservations::
  # Builder`) qui persiste. Pourquoi repasser par le form plutôt que cloner
  # directement :
  #   - un clone immédiat aux MÊMES dates surbookerait l'hébergement ET les
  #     espaces (le veto de dispo compte les Reservation/SpaceReservation) ;
  #   - les paiements déjà encaissés sur la source n'ont pas eu lieu sur le clone ;
  #   - un prix imposé figé ne vaut plus pour un séjour à d'autres dates.
  # On délègue donc la décision de dates/prix à l'admin, via le form.
  #
  # COPIÉ : client + composition (hébergement/mode chambres, espaces + facturation,
  # camping, van, repas, activités réutilisables) — tout ce que
  # `Stays::DraftReconstructor` sait reconstruire.
  # EXCLU :
  #   - toutes les dates (séjour ET éléments datés espace/repas) → re-planification
  #     forcée, anti-surbooking ;
  #   - les paiements → jamais reconstruits par le Draft, et le canal admin n'en
  #     crée aucun à la création ;
  #   - le prix imposé → absent du Draft ; le devis B2C se recalcule et l'admin le
  #     re-saisira si besoin.
  # Le statut du séjour dupliqué reste « pending » (défaut du form NEW).
  #
  # RECALAGE SUR UNE NOUVELLE ARRIVÉE (Michael, 2026-12-14). Sans dates, le
  # formulaire ne sait rien afficher de ce qui est daté : la grille gîte nuit par
  # nuit, la grille espaces, le camping, les hamacs et les activités n'ont aucune
  # colonne, et les repas partent sans date. Malau n'y retrouvait que le client.
  # Avec `arrival_date:`, tout le séjour glisse du même écart : arrivée, départ
  # (même durée), espaces, repas, terrasses, et chaque activité retrouve le
  # créneau de la même activité au même décalage. Les grilles par nuit sont
  # indexées depuis l'arrivée, elles suivent d'elles-mêmes. Une activité sans
  # créneau à la nouvelle date n'est pas reprise : `unmatched_experiences` la
  # nomme pour que l'écran le dise.
  class DuplicateService
    attr_reader :unmatched_experiences

    def self.call(stay:, arrival_date: nil)
      new(stay: stay, arrival_date: arrival_date).call
    end

    def initialize(stay:, arrival_date: nil)
      @stay = stay
      @arrival_date = arrival_date
      @unmatched_experiences = []
    end

    def call
      draft = DraftReconstructor.new(@stay).to_draft
      if @arrival_date && @stay.arrival_date
        shift_dates!(draft, (@arrival_date - @stay.arrival_date).to_i)
      else
        blank_all_dates!(draft)
        draft.arrival_date = @arrival_date if @arrival_date
      end
      draft
    end

    # Écart en jours entre la source et la copie (nil sans recalage).
    def offset
      return nil unless @arrival_date && @stay.arrival_date

      (@arrival_date - @stay.arrival_date).to_i
    end

    private

    # Vide TOUTES les dates du draft : niveau séjour (arrivée/départ) et niveau
    # élément (espaces, repas). L'admin re-date l'ensemble depuis le form.
    def blank_all_dates!(draft)
      draft.arrival_date   = nil
      draft.departure_date = nil
      draft.halls = strip_dates(draft.halls)
      draft.meals = strip_dates(draft.meals)
    end

    # Les dates partent, et l'`id` avec (#219) : les lignes du séjour source ne
    # doivent pas être « reconnues » comme celles de la copie.
    def strip_dates(rows)
      Array(rows).map do |row|
        row = row.symbolize_keys if row.respond_to?(:symbolize_keys)
        row.merge(date: nil).except(:id)
      end
    end

    # Toutes les dates avancent (ou reculent) de `days` jours.
    def shift_dates!(draft, days)
      draft.arrival_date   = @stay.arrival_date + days
      draft.departure_date = @stay.departure_date && (@stay.departure_date + days)
      draft.halls     = shift_rows(draft.halls, days)
      draft.meals     = shift_rows(draft.meals, days)
      draft.terrasses = shift_rows(draft.terrasses, days)
      draft.experiences = shift_experiences(draft.experiences, days)
    end

    def shift_rows(rows, days)
      Array(rows).map do |row|
        row  = row.symbolize_keys if row.respond_to?(:symbolize_keys)
        date = SpaceGridPrefill.parse_date(row[:date])
        row.merge(date: date && (date + days).iso8601).except(:id)
      end
    end

    # Même activité, même décalage : le créneau à la même heure d'abord, sinon
    # le premier de la journée. Aucun créneau → l'activité n'est pas reprise.
    def shift_experiences(rows, days)
      sources = ExperienceAvailability.includes(:experience)
                                      .where(id: Array(rows).map { |row| row[:availability_id] })
                                      .index_by(&:id)
      Array(rows).filter_map do |row|
        source = sources[row[:availability_id].to_i]
        next if source.nil? || source.available_on.nil?

        target = matching_availability(source, source.available_on + days)
        if target.nil?
          @unmatched_experiences << { name: source.experience&.name, date: source.available_on + days }
          next
        end
        row.merge(availability_id: target.id)
      end
    end

    def matching_availability(source, date)
      candidates = ExperienceAvailability.where(experience_id: source.experience_id, available_on: date)
                                         .order(:starts_at).to_a
      candidates.find { |a| a.starts_at == source.starts_at } || candidates.first
    end
  end
end
