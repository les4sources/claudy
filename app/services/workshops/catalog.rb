module Workshops
  # Ce que propose le formulaire public des stages et formations (Michael,
  # 2026-12-26), d'après la page /organiser-un-stage du site : les durées, les
  # gîtes, les salles, l'intendance. Les contraintes vivent ICI, côté serveur ;
  # la page les reçoit en props (`Selection` les revérifie à l'envoi).
  module Catalog
    # `arrivals` : les jours d'arrivée possibles (0 = dimanche), nil = tous.
    # `nights` nil : la durée se choisit (`FREE_NIGHTS`).
    Formula = Data.define(:id, :title, :group, :detail, :hours, :nights, :arrivals, :starts, :min, :max, :capacity)

    # Le Grand-Duc avec les 2 lits de la mezzanine (Michael, 2026-12-26).
    MAX_BEDS = 25
    MAX_CAMPERS = 25
    MAX_OVERNIGHT = MAX_BEDS + MAX_CAMPERS
    MIN_OVERNIGHT = 8
    MAX_DAY = 80
    FREE_NIGHTS = (1..14)
    WEEKEND_MESSAGE = "Les nuits du vendredi et du samedi se louent ensemble. Ajoute une nuit ou change de jour.".freeze

    # Un vendredi, le gîte se libère plus tard (Michael, 2026-12-26).
    FRIDAY_START = "16:00".freeze
    ARRIVAL_HOURS = "Gîte dès 13h le jour d'arrivée, à libérer pour 11h le jour du départ (18h le dimanche).".freeze
    OVERNIGHT = { starts: "13:00", min: MIN_OVERNIGHT, max: MAX_OVERNIGHT, group: "8 à 50 personnes",
                  capacity: "De 8 à 50 personnes, toi compris·e : 25 places en gîte et, d'avril à octobre, 25 places sous tente." }.freeze

    FORMULAS = [
      Formula.new(id: "jour", title: "Une journée", nights: 0, arrivals: nil,
                  detail: "De 8h à 18h, sans nuitée.", hours: "Salle à toi de 8h à 18h.",
                  starts: "08:00", min: 1, max: MAX_DAY, group: "jusqu'à 80 personnes",
                  capacity: "Jusqu'à 80 personnes assises dans la Grande Salle, 50 à l'aise."),
      Formula.new(id: "weekend", title: "Le week-end", nights: 2, arrivals: [5],
                  detail: "Du vendredi au dimanche, 2 nuits.",
                  hours: "Gîte dès 16h le vendredi, salle dès 18h. Tout est à toi jusqu'au dimanche 18h.", **OVERNIGHT),
      Formula.new(id: "trois_jours", title: "Trois jours en semaine", nights: 2, arrivals: [1, 2],
                  detail: "Entre le lundi et le jeudi, 2 nuits.",
                  hours: "#{ARRIVAL_HOURS} Salle dès 8h le premier jour, jusqu'à 17h le dernier.", **OVERNIGHT),
      Formula.new(id: "semaine", title: "La semaine", nights: 4, arrivals: [1],
                  detail: "Du lundi au vendredi, 4 nuits à prix réduit.",
                  hours: "#{ARRIVAL_HOURS} Salle dès 8h le lundi, jusqu'à 17h le vendredi.", **OVERNIGHT),
      Formula.new(id: "libre", title: "Une autre durée", nights: nil, arrivals: nil,
                  detail: "De 1 à 14 nuits, avec le jour d'arrivée de ton choix.",
                  hours: "#{ARRIVAL_HOURS} Si tu arrives un vendredi : gîte dès 16h, salle dès 18h.", **OVERNIGHT)
    ].freeze

    # Lits tels qu'annoncés sur le site, animateur·rice compris·e. Les 2 lits de la
    # mezzanine comptent au Grand-Duc ; à La Hulotte, ils se demandent dans le message.
    LODGINGS = {
      "La Chevêche"  => { beds: 8,  detail: "8 lits · 2 chambres" },
      "La Hulotte"   => { beds: 15, detail: "15 lits · 5 chambres" },
      "Le Grand-Duc" => { beds: MAX_BEDS, detail: "25 lits, mezzanine comprise · 7 chambres" }
    }.freeze
    # La tiny house, proposée à l'animation : un lit double (Michael, 2026-12-26).
    TINY_BEDS = 2
    FULL_PACKAGE_LODGING = Pricing::FullPackage::LODGING_NAME

    HALLS = {
      "petite_salle" => { name: "Petite Salle", max: 20, detail: "45 m², plancher en bois. Jusqu'à 20 personnes, 10 pour du yoga" },
      "grande_salle" => { name: "Grande Salle", max: MAX_DAY, detail: "145 m², sol carrelé, sono. Pour la danse, le chant, les grands groupes" },
      "deux_salles"  => { name: "Les 2 salles", max: MAX_DAY, detail: "La Petite et la Grande Salle ensemble, au tarif duo" }
    }.freeze
    KITCHEN = "cuisine_pro".freeze

    TYPES = ["Yoga ou méditation", "Chant, danse, musique", "Développement personnel", "Permaculture, jardin",
             "Low-tech, artisanat", "Stage enfants ou ados", "Formation professionnelle", "Autre"].freeze
    SETUPS = ["Au sol (tapis, coussins)", "Avec des tables", "En cercle de chaises", "En longue table"].freeze
    CATERING = {
      "autonomie" => "On cuisine nous-mêmes", "traiteur" => "Un traiteur",
      "mixte" => "Un mélange des deux", "inconnu" => "On ne sait pas encore"
    }.freeze
    RECURRING = ["Oui", "Peut-être", "Non"].freeze
    ORGANIZER_TYPES = ["Indépendant·e", "ASBL", "Entreprise", "École", "Autre"].freeze

    # Les tentes, d'avril à octobre (page Bivouac du site).
    CAMPING_MONTHS = (4..10)

    # Une activité accueille 15 personnes au plus, comme aux mises au vert.
    ACTIVITY_MAX = Retreats::Catalog::MAX_PEOPLE

    module_function

    def formula(id) = FORMULAS.find { |formula| formula.id == id.to_s }

    def lodgings
      found = Lodging.where(name: LODGINGS.keys).index_by(&:name)
      LODGINGS.keys.filter_map { |name| found[name] }
    end

    def camping_night?(date) = CAMPING_MONTHS.cover?(date.month)
  end
end
