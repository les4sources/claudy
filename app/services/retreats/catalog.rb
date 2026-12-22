module Retreats
  # Ce que propose le formulaire public des mises au vert (Michael, 2026-12-22) :
  # les trois formules, les gîtes, les salles et les activités. Les contraintes
  # vivent ICI, côté serveur ; la page les reçoit en props et ne fait que les
  # montrer (`Selection` les revérifie à l'envoi).
  module Catalog
    Formula = Data.define(:id, :title, :group, :detail, :hours, :nights, :starts, :ends, :min, :max, :capacity)

    # Toujours 15 personnes au plus, avec ou sans nuit (Michael, 2026-12-22).
    MAX_PEOPLE = 15

    FORMULAS = [
      Formula.new(id: "jour", title: "La journée au vert", group: "jusqu’à 15 personnes", nights: 0,
                  detail: "Une journée de 8h à 18h, salle privative, café, thé et tisanes en libre-service. Sans nuitée.",
                  hours: "Accueil à 8h, fin de journée à 18h.", starts: "08:00", ends: "18:00",
                  min: 1, max: MAX_PEOPLE, capacity: "Jusqu’à 15 personnes en journée."),
      Formula.new(id: "r24", title: "Le 24h résidentiel", group: "6 à 15 personnes", nights: 1,
                  detail: "Entre le lundi et le jeudi. Arrivée à 16h, une nuit sur place, départ le lendemain à 17h.",
                  hours: "Arrivée le lundi, le mardi ou le mercredi à 16h, départ le lendemain à 17h.",
                  starts: "16:00", ends: "17:00", min: 6, max: MAX_PEOPLE, capacity: "De 6 à 15 personnes en résidentiel."),
      Formula.new(id: "long", title: "La longue mise au vert", group: "6 à 15 personnes", nights: 2,
                  detail: "Entre le lundi et le jeudi. Deux nuits, trois jours, avec une ou plusieurs activités.",
                  hours: "Arrivée le lundi ou le mardi à 16h, départ le surlendemain à 17h.",
                  starts: "16:00", ends: "17:00", min: 6, max: MAX_PEOPLE, capacity: "De 6 à 15 personnes en résidentiel.")
    ].freeze

    # Un groupe peut prendre un gîte plus grand que lui, jamais plus petit.
    LODGINGS = {
      "La Chevêche"  => { beds: 8,  detail: "8 personnes max · 2 chambres" },
      "La Hulotte"   => { beds: 16, detail: "15 personnes max · 5 chambres" },
      "Le Grand-Duc" => { beds: 24, detail: "7 chambres · pour prendre ses aises" }
    }.freeze
    TINY_HOUSE = "Tiny house".freeze

    HALLS = {
      "petite_salle" => { name: "Petite Salle", detail: "Idéale pour 15 personnes" },
      "grande_salle" => { name: "Grande Salle", detail: "Si vos ateliers demandent de l'espace" },
      # Au tarif duo de Claudy (`PricingModel::DUO_KEYS`), Michael, 2026-12-22.
      "deux_salles"  => { name: "Les 2 salles", detail: "La Petite et la Grande Salle ensemble" }
    }.freeze

    # Les seules activités proposées ici (Michael, 2026-12-22), retrouvées par
    # leur nom : une fiche absente de Claudy n'est simplement pas proposée.
    EXPERIENCES = {
      donkeys: "Rencontre avec le troupeau d_ânes",
      tour:    "Un tour à la découverte du projet%",
      disc:    "Découverte du disc-golf"
    }.freeze
    EXPERIENCE_MAX = { donkeys: MAX_PEOPLE, tour: MAX_PEOPLE, disc: MAX_PEOPLE }.freeze
    DONKEYS_START = "10h".freeze
    DISC_CAUTION_CENTS = 5_000

    ORGANIZATION_TYPES = ["ASBL", "Profession libérale", "Collectif", "Startup ou PME", "Autre"].freeze
    MOMENTS = { "semaine" => "En semaine", "weekend" => "Le week-end", "egal" => "Peu importe" }.freeze
    MEALS = { "souper" => "Souper", "petit_dejeuner" => "Petit-déjeuner", "midi" => "Repas de midi" }.freeze
    MAX_MARGIN = 7

    module_function

    # Les espaces de Claudy que recouvre un choix de salle.
    def hall_spaces(key) = key == "deux_salles" ? %w[petite_salle grande_salle] : [key]

    def formula(id) = FORMULAS.find { |formula| formula.id == id.to_s }

    # Dans l'ordre du plus petit au plus grand : le premier qui convient est
    # celui qu'on propose.
    def lodgings
      found = Lodging.where(name: LODGINGS.keys).index_by(&:name)
      LODGINGS.keys.filter_map { |name| found[name] }
    end

    def tiny_house = Lodging.find_by(name: TINY_HOUSE)

    def experience(key) = Experience.where("name ILIKE ?", EXPERIENCES.fetch(key)).order(:id).first
  end
end
