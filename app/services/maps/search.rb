# La recherche de la carte (epic #348, phase 14) : quels objets de la couche du
# mode actif répondent à une saisie.
#
# Côté serveur pour tous les modes, plutôt que sur les données déjà chargées par
# la carte : ce qu'on cherche ne vit pas toujours dans le GeoJSON (libellé des
# tâches, corps des messages d'un fil, client présent
# au jour choisi). Le résultat est une liste d'identifiants de
# `MapFeature` VIVANTS de la couche du mode, que la carte allume.
#
# Décision 10 : chaque mode cherche dans SES champs, jamais de recherche globale.
#
# La comparaison ignore la casse ET les accents (`AccentFolding`, `translate()`
# natif, sans l'extension `unaccent`) : « cheveche » trouve « la Chevêche ».
module Maps
  class Search
    MODES = %w[management network comments biodiversity venues welcome].freeze

    # Un nom ou une description traduits (`{fr, en, nl}`) : une langue suffit.
    I18N_MATCH = "EXISTS (SELECT 1 FROM jsonb_each_text(map_features.%<column>s) AS t(locale, value) " \
                 "WHERE #{AccentFolding.sql('t.value')} LIKE :q)".freeze

    # Les notes d'un réseau sont du HTML (`Maps::RichNotes`) : on cherche dans
    # ce qui se lit.
    NOTES_MATCH = "EXISTS (SELECT 1 FROM jsonb_each_text(map_features.description_i18n) AS t(locale, value) " \
                  "WHERE #{AccentFolding.sql("regexp_replace(t.value, '<[^>]+>|&nbsp;', ' ', 'g')")} LIKE :q)".freeze

    attr_reader :mode, :query

    def self.supported?(mode) = MODES.include?(mode.to_s)

    # `layer_id` : la couche réseau active — les trois réseaux partagent le mode `network`.
    def initialize(mode:, query: nil, date: Date.current, layer_id: nil)
      @mode = mode.to_s
      raise ArgumentError, "#{mode} n'est pas un mode de recherche" unless self.class.supported?(@mode)

      @query = query.to_s.squish
      @date = date
      @layer_id = layer_id
    end

    def feature_ids
      return [] if query.blank?

      send(:"#{mode}_scope").ordered.pluck(:id)
    end

    private

    def like = AccentFolding.pattern(query)

    # « colonne LIKE motif », casse et accents neutralisés des deux côtés.
    def folded(expression) = "#{AccentFolding.sql(expression)} LIKE"

    # Les objets vivants (default_scope) des couches vivantes du mode.
    def base
      layers = MapLayer.where(kind: mode)
      layers = layers.where(id: @layer_id) if mode == "network" && @layer_id.present?
      MapFeature.where(map_layer_id: layers.select(:id))
    end

    def i18n_match(column) = format(I18N_MATCH, column: column)

    def management_scope
      tasks = MapTask.where(subject_type: "MapFeature").where("#{folded('map_tasks.label')} ?", like).select(:subject_id)
      base.where("#{i18n_match(:name_i18n)} OR #{folded("map_features.properties->>'management_notes'")} :q", q: like)
          .or(base.where(id: tasks))
    end

    def welcome_scope
      base.where("#{i18n_match(:name_i18n)} OR #{i18n_match(:description_i18n)}", q: like)
    end

    def biodiversity_scope
      base.where("#{folded("map_features.properties->>'species_common'")} :q " \
                 "OR #{folded("map_features.properties->>'species_latin'")} :q", q: like)
    end

    # Le corps de n'importe quel message vivant du fil, racine ou réponse.
    def comments_scope
      base.where(id: MapComment.where("#{folded('map_comments.body')} ?", like).select(:map_feature_id))
    end

    # Le nom, les notes (sans leurs balises), et le type de nœud par sa clé ou son libellé
    # (« vanne » trouve les nœuds `valve`).
    def network_scope
      needle = fold(query)
      node_types = MapLayer::NODE_TYPES.values.flat_map do |types|
        types.select { |key, label| fold(key).include?(needle) || fold(label).include?(needle) }.keys
      end.uniq
      base.where("#{i18n_match(:name_i18n)} OR #{NOTES_MATCH} " \
                 "OR map_features.properties->>'node_type' IN (:node_types)",
                 q: like, node_types: node_types.presence || [""])
    end

    # Le nom du tracé, du gîte ou de la salle qu'il représente, et le nom du
    # client présent ce jour-là (`Maps::DayOccupancy`, statut confirmé seul).
    def venues_scope
      venue_ids = Lodging.where("#{folded('lodgings.name')} ?", like).map { |lodging| ["Lodging", lodging.id] } +
                  Space.where("#{folded('spaces.name')} ?", like).map { |space| ["Space", space.id] }
      by_venue = MapFeatureVenue.where(venue_type: "Lodging", venue_id: venue_ids.filter_map { |t, id| id if t == "Lodging" })
                                .or(MapFeatureVenue.where(venue_type: "Space", venue_id: venue_ids.filter_map { |t, id| id if t == "Space" }))
                                .select(:map_feature_id)

      base.where(i18n_match(:name_i18n), q: like).or(base.where(id: by_venue)).or(base.where(id: present_customer_feature_ids))
    end

    # Une requête par lieu tracé (une vingtaine au domaine) : acceptable pour
    # une recherche tapée, et c'est la même lecture que la fiche du lieu.
    def present_customer_feature_ids
      needle = fold(query)
      day = Maps::DayOccupancy.new(@date)
      links = MapFeatureVenue.where(map_feature_id: base.select(:id)).includes(:venue)
      links.select do |link|
        venue = link.venue
        next false unless venue

        groups = link.venue_type == "Lodging" ? day.lodging_groups(venue) : day.space_groups(venue)
        groups.any? { |group| fold(group.stay&.customer&.name).include?(needle) }
      end.map(&:map_feature_id).uniq
    end

    def fold(text) = AccentFolding.fold(text)
  end
end
