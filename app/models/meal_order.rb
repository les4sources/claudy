# Commande de CUISINE — repas, buffet ou apéro (epic #66 phase 3, étendu par
# l'epic Cuisine #219 phase 1). Rattachée DIRECTEMENT au séjour (`has_many` sur
# Stay, comme `ExperienceBooking`), PAS via `StayItem` : un repas n'occupe pas le
# calendrier. `date` est nullable pour tolérer les repas du funnel public
# (forme `{kind, people}` sans date).
#
# Deux états INDÉPENDANTS cohabitent, et c'est volontaire (décision Michael
# 2026-09-06) :
#   - `status`     — où en est le CLIENT, tenu à la main par l'accueil ;
#   - `validation` — où en est la CUISINE, tenu par la personne qui cuisine.
# Une demande d'info acceptée par Stéphanie reste une demande d'info : elle ne
# compte pas dans le total du séjour tant que le client n'a pas demandé fermement.
# == Schema Information
#
# Table name: meal_orders
#
#  id                     :bigint           not null, primary key
#  bread_reminder_sent_at :datetime
#  cancellation_reason    :text
#  contact_label          :string
#  cook_fee_cents         :integer
#  cook_settled_on        :date
#  cost_cents             :integer
#  cost_notes             :text
#  date                   :date
#  deleted_at             :datetime
#  kind                   :string
#  moment                 :string
#  notes                  :text
#  origin                 :string           default("client"), not null
#  people                 :integer          default(1), not null
#  price_cents            :integer
#  refusal_reason         :text
#  status                 :string           default("requested"), not null
#  unit_price_cents       :integer
#  validated_at           :datetime
#  validation             :string           default("pending"), not null
#  created_at             :datetime         not null
#  updated_at             :datetime         not null
#  responsible_human_id   :bigint
#  stay_id                :bigint
#
# Indexes
#
#  index_meal_orders_on_deleted_at            (deleted_at)
#  index_meal_orders_on_origin                (origin)
#  index_meal_orders_on_responsible_human_id  (responsible_human_id)
#  index_meal_orders_on_status                (status)
#  index_meal_orders_on_stay_id               (stay_id)
#  index_meal_orders_on_validation            (validation)
#
# Foreign Keys
#
#  fk_rails_...  (responsible_human_id => humans.id)
#  fk_rails_...  (stay_id => stays.id)
#
class MealOrder < ApplicationRecord
  # `trio` reste dans la liste — d'anciennes lignes pourraient exister — mais il
  # n'est PLUS proposable (issue #238) : c'est devenu le bouton « Trio » de la
  # grille, qui coche midi + goûter + soir. `meal.trio.per_person` ne sert plus
  # qu'à la remise de formule.
  KINDS       = %w[repas petit_dejeuner gouter trio buffet_vege buffet_viande apero].freeze
  MOMENTS     = %w[matin midi soir gouter].freeze
  STATUSES    = %w[inquiry requested confirmed cancelled].freeze
  VALIDATIONS = %w[pending accepted refused].freeze
  FAMILIES    = %w[repas buffet apero].freeze
  # D'OÙ VIENT LA DEMANDE (epic #321, phase 2, décision 3). Malau propose souvent
  # un repas au groupe de sa propre initiative, avant que le client ait rien
  # demandé ; trois semaines plus tard, devant la ligne, elle ne sait plus qui
  # relancer. L'origine répond à cette question, et à elle seule.
  ORIGINS     = %w[client reception].freeze

  # Famille = qui cuisine. Elle porte le comportement (la famille `repas` passe
  # par la validation email de Stéphanie ; buffet et apéro par « je m'en charge »).
  KIND_FAMILIES = {
    "repas"         => "repas",
    "petit_dejeuner" => "repas",
    "gouter"        => "repas",
    "trio"          => "repas",
    "buffet_vege"   => "buffet",
    "buffet_viande" => "buffet",
    "apero"         => "apero"
  }.freeze

  # Source UNIQUE des libellés de type — vues admin, page client, fusion, emails.
  KIND_LABELS = {
    "repas"         => "Repas (midi ou soir)",
    "petit_dejeuner" => "Petit déjeuner",
    "gouter"        => "Goûter",
    "trio"          => "Formule trio (midi + goûter + soir)",
    "buffet_vege"   => "Buffet végétarien",
    "buffet_viande" => "Buffet avec viande",
    "apero"         => "Apéro produits locaux"
  }.freeze

  MOMENT_LABELS     = { "matin" => "Matin", "midi" => "Midi", "soir" => "Soir", "gouter" => "Goûter" }.freeze
  FAMILY_LABELS     = { "repas" => "Repas", "buffet" => "Buffet", "apero" => "Apéro" }.freeze
  # Pour les phrases d'avertissement : « … pour les buffets ».
  FAMILY_PLURALS    = { "repas" => "repas", "buffet" => "buffets", "apero" => "apéros" }.freeze
  STATUS_LABELS     = { "inquiry" => "Demande d'info", "requested" => "Demande ferme",
                        "confirmed" => "Confirmé", "cancelled" => "Annulé" }.freeze
  VALIDATION_LABELS = { "pending" => "En attente", "accepted" => "Acceptée",
                        "refused" => "Refusée" }.freeze
  ORIGIN_LABELS     = { "client" => "Demande du client",
                        "reception" => "Proposée par l'accueil" }.freeze
  # Version courte, pour la pastille de la table : la table est déjà large.
  ORIGIN_SHORT_LABELS = { "client" => "Client", "reception" => "Accueil" }.freeze

  # Champs dont le changement invalide un accord déjà donné par la cuisine.
  # Le prix, les notes, le responsable et les coûts n'en font PAS partie.
  VALIDATION_SENSITIVE_FIELDS = %w[kind date moment people].freeze

  # Jeton du lien de validation posé dans l'email au responsable (phase 4) :
  # portée unique, expiration — impossible à forger ni à rejouer ailleurs.
  TOKEN_PURPOSE = :validate_meal_order
  TOKEN_TTL = 30.days

  # Une demande peut naître AVANT le séjour (issue #315) : un groupe téléphone,
  # Malau pose la question à la cuisine tout de suite. `contact_label` dit alors
  # pour qui elle est. Voir `client_label` et le scope `orphan`.
  belongs_to :stay, optional: true
  belongs_to :responsible_human, class_name: "Human", optional: true

  # La ligne du relevé qui paie la personne qui a cuisiné (`Kitchen::CookShare`).
  has_one :carrier_statement_line, dependent: :restrict_with_error
  has_one :carrier_statement, through: :carrier_statement_line

  # Interrupteur des notifications, pour les migrations de données, les imports
  # et les specs qui ne testent pas les emails.
  attr_accessor :skip_notifications

  has_paper_trail
  has_soft_deletion default_scope: true

  monetize :price_cents, allow_nil: true
  monetize :cost_cents, allow_nil: true

  validates :kind, presence: true, inclusion: { in: KINDS }
  validates :people, numericality: { only_integer: true, greater_than: 0 }
  validates :moment, inclusion: { in: MOMENTS }, allow_blank: true
  validates :status, inclusion: { in: STATUSES }
  validates :validation, inclusion: { in: VALIDATIONS }
  validates :origin, inclusion: { in: ORIGINS }
  validates :refusal_reason, presence: { message: "est obligatoire pour un refus" }, if: :refused?
  # Un séjour, ou un texte libre : jamais ni l'un ni l'autre. Une demande dont on
  # ne sait pas pour qui elle est ne sert à personne.
  validate :stay_or_contact_label
  validates :cook_fee_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: true
  validate :cook_payout_frozen_once_reported

  # Visible partout : tout sauf ce qui est annulé côté client ou refusé côté cuisine.
  scope :active, -> { where.not(status: "cancelled").where.not(validation: "refused") }
  # Compte dans le total du séjour : une demande d'info ne facture rien, et une
  # demande ORPHELINE non plus — tant qu'elle n'a pas de séjour, il n'y a rien à
  # facturer ni personne à facturer (décision Michael 2026-09-14, issue #315).
  scope :billable, lambda {
    where(status: %w[requested confirmed]).where.not(validation: "refused").where.not(stay_id: nil)
  }
  # Sans séjour : l'étape normale entre le premier coup de fil et la réservation.
  scope :orphan,   -> { where(stay_id: nil) }
  scope :attached, -> { where.not(stay_id: nil) }
  scope :pending_validation, -> { where(validation: "pending").where.not(status: "cancelled") }
  scope :chronological, -> { order(Arel.sql("date ASC NULLS LAST"), :id) }
  # Les vues de TRAVAIL trient les lignes sans date EN TÊTE (epic #321, phase 1) :
  # une demande dont la date n'est pas fixée est la plus urgente à traiter, pas
  # la moins — c'est celle dont on ne sait encore rien.
  scope :undated_first, -> { order(Arel.sql("date ASC NULLS FIRST"), :id) }
  scope :antichronological, -> { order(Arel.sql("date DESC NULLS LAST"), id: :desc) }
  # « À venir » inclut les lignes SANS date : une demande dont la date n'est pas
  # encore fixée est vivante, elle ne doit pas tomber dans les archives.
  scope :upcoming, -> { where("date >= ? OR date IS NULL", Date.current) }
  scope :past, -> { where("date < ?", Date.current) }
  scope :of_family, ->(family) { where(kind: KIND_FAMILIES.select { |_, f| f == family.to_s }.keys) }
  scope :of_origin, ->(origin) { where(origin: origin.to_s) }
  # Refusées par la cuisine mais encore à servir : Michael doit prévoir autre
  # chose. Une ligne annulée par le client, elle, n'est plus à couvrir.
  scope :to_cover, -> { where(validation: "refused").where.not(status: "cancelled").upcoming }

  # Un petit déjeuner se sert le matin : on ne le demande pas.
  before_validation -> { self.moment = "matin" }, if: -> { kind == "petit_dejeuner" }
  before_create :assign_default_responsible
  before_save :reset_validation_on_sensitive_change
  before_save :recompute_price
  after_save :sync_draft_statement_line
  after_commit :notify_kitchen, on: [:create, :update]
  # La remise de formule est DÉRIVÉE : elle se recalcule dès qu'une des lignes
  # du jour bouge. Passer par `after_commit` couvre les trois façons de la
  # rompre — un refus de la cuisine, une annulation client, une suppression.
  after_commit :refresh_trio_discount, on: %i[create update destroy]

  def self.label_for(kind) = KIND_LABELS[kind.to_s] || kind.to_s.tr("_", " ").capitalize

  def self.origin_label_for(origin) = ORIGIN_LABELS[origin.to_s] || origin.to_s

  def label = self.class.label_for(kind)
  def moment_label = MOMENT_LABELS[moment.to_s]
  def family = KIND_FAMILIES[kind.to_s]
  def family_label = FAMILY_LABELS[family]
  def status_label = STATUS_LABELS[status.to_s]
  def validation_label = VALIDATION_LABELS[validation.to_s]
  def origin_label = self.class.origin_label_for(origin)
  def origin_short_label = ORIGIN_SHORT_LABELS[origin.to_s] || origin.to_s
  def from_client? = origin.to_s == "client"
  def from_reception? = origin.to_s == "reception"

  STATUSES.each { |s| define_method("#{s}?") { status.to_s == s } }
  VALIDATIONS.each { |v| define_method("#{v}?") { validation.to_s == v } }

  def active?   = !cancelled? && !refused?
  def billable? = stay_id.present? && %w[requested confirmed].include?(status.to_s) && !refused?
  def past?     = date.present? && date < Date.current
  def orphan?   = stay_id.blank?

  # SOURCE UNIQUE du nom à afficher pour une demande — page Cuisine, emails,
  # liste de courses, reporting. Le client du séjour quand il y en a un, sinon
  # le texte libre noté au premier contact.
  #
  # `contact_label` n'est JAMAIS effacé au rattachement : c'est la trace de ce
  # que Malau avait sous la main au téléphone, et il peut différer du nom du
  # client finalement enregistré.
  def client_label
    stay&.customer&.name.presence || contact_label.presence || "Sans nom"
  end

  # Rattache la demande à un séjour, a posteriori. Idempotent côté « déjà
  # rattachée » : on ne déplace jamais une demande d'un séjour à un autre —
  # le détachement n'est pas au programme (issue #315, hors périmètre).
  def attach_to_stay!(target)
    return false if stay_id.present? || target.blank?

    update!(stay: target)
  end

  # Qui a la main sur la ligne (page Cuisine). La cuisine tant qu'elle n'a pas
  # répondu ou que personne ne s'en charge ; l'accueil ensuite, pour suivre le
  # client ; « à couvrir » quand la cuisine s'est désistée avant la date. nil
  # quand il n'y a plus rien à faire — ligne passée, annulée, ou prête.
  #
  # On lit l'ASSOCIATION `responsible_human`, pas la colonne : un membre
  # désactivé laisse l'id rempli et l'association à nil.
  def next_actor
    return nil if cancelled? || past?
    return :to_cover if refused?
    return :kitchen if pending? || responsible_human.nil?
    return :reception if inquiry? || requested?

    nil
  end

  # LE statut affiché sur la page Cuisine (2026-10-19) : un seul mot, calculé à
  # partir des deux états, qui dit qui a la main. Les deux colonnes `status` et
  # `validation` restent la vérité en base ; c'est leur lecture croisée — douze
  # combinaisons — qui perdait Stéphanie et Malau.
  #   - to_validate : la cuisine n'a pas dit oui, ou personne ne s'en charge ;
  #   - inquiry     : la cuisine est d'accord, le client se renseigne encore ;
  #   - planned     : cuisine et client d'accord (ferme ou confirmé), on cuisine ;
  #   - to_cover    : la cuisine a dit non, l'accueil cherche une solution.
  # nil pour une ligne annulée : elle est sortie du jeu.
  BOARD_STATUSES = %w[to_validate inquiry planned to_cover].freeze
  BOARD_STATUS_LABELS = { "to_validate" => "À valider", "inquiry" => "Demande d'info",
                          "planned" => "Prévu", "to_cover" => "À couvrir" }.freeze

  def board_status
    return nil if cancelled?
    return "to_cover" if refused?
    return "to_validate" if pending? || responsible_human.nil?
    return "inquiry" if inquiry?

    "planned"
  end

  def board_status_label = BOARD_STATUS_LABELS[board_status]

  # Tarif €/pers effectivement appliqué : l'override de la ligne d'abord, le
  # barème (table `rates`, puis constante) ensuite.
  def unit_price_effective_cents
    unit_price_cents || Pricing::Catalog.meal_per_person_cents(kind).to_i
  end

  def validation_token
    signed_id(purpose: TOKEN_PURPOSE, expires_in: TOKEN_TTL)
  end

  # Résout un jeton. nil si invalide, expiré ou émis pour une autre portée —
  # jamais d'exception.
  def self.find_by_validation_token(token)
    find_signed(token, purpose: TOKEN_PURPOSE)
  end

  # La cuisine accepte. Idempotent : un lien cliqué deux fois ne change rien.
  def accept!
    return self if accepted?

    update!(validation: "accepted", validated_at: Time.current, refusal_reason: nil)
    self
  end

  # La cuisine refuse ou se désiste. Le motif est obligatoire — la validation du
  # modèle fait foi, un motif vide lève `RecordInvalid`.
  def refuse!(reason)
    update!(validation: "refused", refusal_reason: reason, validated_at: nil)
    self
  end

  # Avertissements d'usage (epic #219, phase 2) : ce que la personne qui
  # cuisine annonce d'habitude, dépassé par cette ligne. On le DIT, on ne bloque
  # jamais — un groupe de 35 est déjà passé, et il fallait le servir.
  def warnings
    list = []
    cap = Kitchen::Config.max_people(family)
    list << "Au-delà du plafond de #{cap} convives pour les #{family_plural}" if cap && people.to_i > cap

    lead = Kitchen::Config.lead_days(family)
    if lead && date.present? && (date - Date.current).to_i < lead
      list << "Date à moins de #{lead} jours, délai habituel pour les #{family_plural}"
    end
    list
  end

  # Cette ligne bénéficie-t-elle de la remise de formule (issue #238) ? Dérivé,
  # pas stocké : c'est l'état des trois lignes du jour qui fait foi.
  def trio_discounted?
    return false unless family == "repas" && stay_id.present? && date.present?

    Kitchen::TrioDiscount.new(stay: stay, date: date).forms_trio?
  end

  # Ce qu'on doit à la personne qui a cuisiné : montant posé, ou règle.
  def cook_fee_effective_cents = Kitchen::CookShare.new(self).fee_cents

  # Marge de la ligne, une fois le coût réel saisi (phase 5).
  def margin_cents
    return nil if cost_cents.nil?

    price_cents.to_i - cost_cents.to_i
  end

  private

  # Même règle que pour une activité (`ExperienceBooking`) : une fois sur un
  # relevé, qui est payé ne change plus ; combien, seulement en brouillon.
  def cook_payout_frozen_once_reported
    return unless persisted? && (responsible_human_id_changed? || cook_fee_cents_changed? || cook_settled_on_changed?)
    return if carrier_statement_line.nil?
    return if carrier_statement.draft? && !responsible_human_id_changed? && !cook_settled_on_changed?

    errors.add(:base, "Ce service figure sur un relevé de rémunération : qui l'a cuisiné et combien sont figés. " \
                      "Retire-le du relevé en brouillon, ou rouvre le relevé.")
  end

  # Prix, convives ou part corrigés : le relevé en brouillon suit.
  def sync_draft_statement_line
    return unless %w[kind people price_cents unit_price_cents cook_fee_cents date moment].any? { |f| saved_change_to_attribute?(f) }
    return unless carrier_statement&.draft?

    carrier_statement_line.update!(fee_cents: cook_fee_effective_cents, occurred_on: date,
                                   label: CarrierStatements::Generate.meal_label(self))
    carrier_statement.reload.recompute_total
    carrier_statement.save!
  end

  def stay_or_contact_label
    return if stay_id.present? || stay.present?
    return if contact_label.to_s.strip.present?

    errors.add(:contact_label, "est obligatoire tant que la demande n'a pas de séjour")
  end

  # Le jour touché, et celui qu'on vient de quitter quand la date a changé :
  # rompre une formule en déplaçant une ligne doit rendre son tarif plein à
  # l'ancienne journée.
  def refresh_trio_discount
    return if stay_id.blank?

    dates = [date, previous_changes["date"]&.first].compact.uniq
    dates.each { |day| Kitchen::TrioDiscount.new(stay: stay, date: day).apply! }
  end

  def family_plural = FAMILY_PLURALS[family] || family.to_s

  # Les emails de la cuisine (phase 4) : c'est le notifier qui décide lequel
  # part et vers qui, à partir de ce que cette sauvegarde a réellement changé.
  def notify_kitchen
    return if skip_notifications

    Kitchen::Notifier.new(order: self, changes: previous_changes).call
  end

  # Qui s'en charge quand personne n'est nommé : le responsable par défaut de la
  # famille (Paramètres > Cuisine). Vaut pour les deux chemins de saisie, le
  # formulaire du séjour comme celui de la page Cuisine.
  def assign_default_responsible
    return if responsible_human_id.present?

    self.responsible_human = Kitchen::Config.default_human(family)
  end

  # `price_cents` reste le TOTAL de la ligne. On le recalcule dès qu'un de ses
  # facteurs bouge — jamais sur un simple changement de notes ou de statut, pour
  # qu'un total corrigé à la main survive au reste de l'édition.
  def recompute_price
    # Un total posé explicitement dans la MÊME sauvegarde fait foi : c'est la
    # correction à la main, et le devis du funnel qui persiste son propre montant.
    return if will_save_change_to_price_cents? && price_cents.present?
    return unless price_cents.nil? || will_save_change_to_kind? ||
                  will_save_change_to_people? || will_save_change_to_unit_price_cents?

    self.price_cents = unit_price_effective_cents * people.to_i
  end

  # Changer la date, le moment, le type ou le nombre de convives d'une demande
  # déjà acceptée rouvre la question côté cuisine : elle repasse en attente et la
  # phase 4 en préviendra le responsable. Un accord ou un refus posé dans la même
  # sauvegarde a le dernier mot.
  #
  # Sauf pour un service PASSÉ : corriger après coup un séjour terminé (convives
  # réels, date mal saisie) ne redemande rien à une cuisine qui a déjà servi.
  def reset_validation_on_sensitive_change
    return unless validation == "accepted"
    return if past?
    return if will_save_change_to_validation?
    return unless VALIDATION_SENSITIVE_FIELDS.any? { |f| will_save_change_to_attribute?(f) }

    self.validation   = "pending"
    self.validated_at = nil
  end
end
