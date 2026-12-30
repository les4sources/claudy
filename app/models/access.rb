# Rôles d'accès (Michael, 2026-10-09). Un compte porte un ou plusieurs rôles
# (`User#access_roles`) ; chaque rôle ouvre des SECTIONS de l'app, en lecture ou
# en écriture. Les droits de plusieurs rôles s'additionnent.
#
# Fermé par défaut : un contrôleur qui ne déclare pas sa section
# (`access_section`, cf. `AccessControl`) est réservé aux Sourciers. Ouvrir un
# écran à un autre rôle est donc toujours un geste explicite, ici et dans le
# contrôleur.
#
# À ne pas confondre avec `Role` / `HumanRole` : ce sont les rôles DU JOUR
# (veilleur, ligne de garde…), sans rapport avec ce qu'un compte peut ouvrir.
module Access
  ROLES = {
    "sourcier" => { label: "Sourcier", description: "Tout, sauf la Comptabilité ; seul à lire la Situation financière" },
    "communication" => { label: "Communication", description: "Événements et activités, calendrier en lecture" },
    "kid" => { label: "Kid", description: "Calendrier et carte, en lecture seule" },
    "administratif" => { label: "Administratif", description: "Seul à ouvrir la Comptabilité ; Comptes et documents, calendrier en lecture" },
    # Michael, 2026-10-13 : n'ouvrait rien ; le Guide (2026-10-19) est sa
    # première section, en attendant la sienne.
    "anier" => { label: "Ânier·ère", description: "Le Guide, en lecture (section à venir)" },
    # Un compte « Restreint à ses activités » l'est d'office dans le Guide
    # (`User#guide_roles`) ; le cocher ouvre les mêmes chapitres à un compte
    # qui n'est pas restreint.
    "porteur" => { label: "Porteur·euse", description: "Les chapitres du Guide ouverts aux porteurs d'activité" },
    # La personne externe qui suit les comptes de la SSI (Michael, 2026-12-30).
    "compta_ssi" => { label: "Compta SSI", description: "Pour une personne externe : la comptabilité de la SSI seule, en lecture. Rien des autres structures, ni du reste de Claudy" }
  }.freeze

  ROLE_NAMES = ROLES.keys.freeze

  # Un rôle EXTERNE n'est pas de la maison : ni tableau de bord, ni
  # notifications, ni messagerie, ni Guide. Il n'ouvre que sa section.
  EXTERNAL_ROLES = %w[compta_ssi].freeze
  TEAM_ROLES = (ROLE_NAMES - EXTERNAL_ROLES).freeze

  # Les sections qu'un rôle autre que Sourcier peut ouvrir. `:full` (tout le
  # reste) n'en fait pas partie : il n'appartient qu'aux Sourciers.
  SECTIONS = {
    everyone: "Mon espace (tableau de bord, notifications)",
    calendar: "Agenda",
    events: "Événements et activités",
    accounts: "Comptes",
    accounting: "Comptabilité",
    # La comptabilité d'UNE structure, en lecture (`ENTITY_FORMS`) : seulement
    # les écrans déclarés par `open_to_entity_readers`, et seulement les données
    # de cette structure (`Accounting::EntityScope`).
    entity_accounting: "Comptabilité d'une structure",
    # Ce que les administrateurs lisent pour décider (Michael, 2026-11-12) :
    # comment va chaque structure, ce qui l'attend, ce qu'il faut trancher.
    situation: "Situation financière",
    map: "Carte du domaine",
    # Le Guide des 4 Sources (Michael, 2026-10-19) : lu par TOUS les rôles,
    # écrit par les Sourciers. Donner `:write` à un rôle lui ouvre l'admin.
    guide: "Le Guide des 4 Sources",
    # Les documents du collectif (Michael, 2026-11-12) : PDF, contrats,
    # statuts… Ouverts aux Sourciers et à l'Administratif, en écriture.
    documents: "Documents"
  }.freeze

  # Ce que chaque rôle ouvre : `:write` (consulter et modifier) ou `:read`
  # (consulter seulement). Le Sourcier a tout, il n'est pas listé.
  GRANTS = {
    "communication" => { calendar: :read, events: :write, guide: :read },
    "kid" => { calendar: :read, map: :read, guide: :read },
    "administratif" => { calendar: :read, accounts: :write, accounting: :write, documents: :write, guide: :read },
    "anier" => { guide: :read },
    "porteur" => { guide: :read },
    "compta_ssi" => { entity_accounting: :read }
  }.freeze

  # La structure que lit chaque rôle de `:entity_accounting`, par sa forme.
  ENTITY_FORMS = { "compta_ssi" => "simple_company" }.freeze

  LEVELS = { read: 1, write: 2 }.freeze

  # Les sections RÉSERVÉES (Michael, 2026-11-12) : elles n'appartiennent qu'aux
  # rôles listés, Sourcier compris. La Comptabilité est l'outil de qui tient
  # les comptes (Administratif) ; la Situation financière, la lecture de qui
  # décide (Sourcier). Un Sourcier qui tient aussi les comptes porte les deux
  # rôles.
  EXCLUSIVE = {
    accounting: %w[administratif],
    situation: %w[sourcier],
    entity_accounting: ENTITY_FORMS.keys
  }.freeze

  # Le niveau d'accès que des rôles donnent sur une section : `:write`, `:read`
  # ou `nil`. `:everyone` s'ouvre à tout compte dont un rôle ouvre au moins une
  # section : un rôle qui n'ouvrirait rien ne donnerait pas non plus l'espace
  # personnel.
  def self.level(roles, section)
    roles = Array(roles).map(&:to_s) & ROLE_NAMES
    return nil if roles.empty?
    if (allowed = EXCLUSIVE[section.to_sym])
      return nil if (roles & allowed).empty?

      return section.to_sym == :entity_accounting ? :read : :write
    end
    return :write if roles.include?("sourcier")

    grants = (roles - EXTERNAL_ROLES).map { |role| GRANTS.fetch(role, {}) }
    return (grants.any?(&:present?) ? :write : nil) if section.to_sym == :everyone

    grants.filter_map { |grant| grant[section.to_sym] }.max_by { |level| LEVELS[level] }
  end

  # Les formes des structures dont ces rôles lisent la comptabilité.
  def self.entity_forms(roles) = ENTITY_FORMS.values_at(*Array(roles).map(&:to_s)).compact

  def self.label(role) = ROLES.dig(role.to_s, :label) || role.to_s
end
