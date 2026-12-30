# == Schema Information
#
# Table name: humans
#
#  id               :bigint           not null, primary key
#  actions_enabled  :boolean          default(TRUE), not null
#  cycle_active     :boolean          default(FALSE)
#  deleted_at       :datetime
#  description      :text
#  email            :string
#  iban             :text
#  iban_holder_name :string
#  name             :string
#  phone            :string
#  photo            :string
#  roles_enabled    :boolean          default(TRUE), not null
#  status           :string           default("active")
#  summary          :string
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  carrier_payee_id :bigint
#
# Indexes
#
#  index_humans_on_carrier_payee_id  (carrier_payee_id)
#
# Foreign Keys
#
#  fk_rails_...  (carrier_payee_id => third_parties.id)
#
class Human < ApplicationRecord
  has_many :project_carriers, dependent: :destroy
  has_many :projects, through: :project_carriers
  has_many :experiences
  has_many :services
  has_many :cycle_actions, dependent: :destroy
  # Les intentions du membre, cycle par cycle (epic #330, phase 3).
  has_many :cycle_targets, dependent: :destroy
  has_many :delegated_cycle_actions, class_name: "CycleAction", foreign_key: :delegate_to_human_id

  has_one :user
  # Par qui passe sa rémunération de porteur d'activité, quand ce n'est pas
  # lui-même (la SPRL Domaine d'Ahinvaux pour Olivier, Seb, Magali). Vide = on
  # le paie directement.
  belongs_to :carrier_payee, class_name: "ThirdParty", optional: true

  # Les pôles de la personne (epic #239, phase 4). La fiche et l'index en ont
  # besoin pour montrer où chacun s'engage ; l'appartenance elle-même continue
  # de se modifier depuis l'écran du pôle, pas ici.
  has_many :team_memberships, dependent: :destroy
  has_many :teams, through: :team_memberships

  has_and_belongs_to_many :tasks
  has_and_belongs_to_many :gathering_actions, join_table: :gathering_action_humans
  has_many :carried_agenda_items, class_name: "AgendaItem", foreign_key: :carrier_id, dependent: :nullify

  scope :cycle_active, -> { where(cycle_active: true) }
  # Membres pour lesquels la gestion des rôles (veilleur, nourrissage…) est
  # activée. Un membre avec `roles_enabled: false` reste dans l'équipe mais
  # n'apparaît plus dans les écrans d'assignation de rôles.
  scope :roles_enabled, -> { where(roles_enabled: true) }
  # Personnes à qui on peut confier une action de rassemblement (Michael
  # 2026-12-17) : `actions_enabled: false` les retire des listes « Qui ».
  scope :actions_enabled, -> { where(actions_enabled: true) }
  # Personnes pouvant recevoir un compte d'accès (un email est requis pour
  # créer le User Devise). Cf. epic #25 — Phase 2 (comptes porteurs).
  scope :with_email, -> { where.not(email: [nil, ""]) }

  self.table_name = "humans"

  has_paper_trail
  has_soft_deletion default_scope: true

  # Une coordonnée bancaire n'a pas à être lisible dans un dump de base
  # (epic #246, décision 5). Pour un enfant, l'IBAN est celui d'un parent :
  # `iban_holder_name` dit alors sur quel compte le virement part vraiment.
  encrypts :iban

  has_rich_text :description

  mount_uploader :photo, HumanAvatarUploader

  default_scope -> { where(status: "active").order(:name) }

	validates :name,
            presence: true,
            uniqueness: true

  validates :iban, iban: true, allow_blank: true

  before_validation :normalize_iban
  before_validation :normalize_phone

  # Ligne de garde : le webhook Twilio compose ce numéro. Stocké en E.164
  # (+32…) ; une saisie locale (« 0470 12 34 56 ») est lue comme belge.
  validate :phone_must_be_valid

  # Les humains actifs qu'on peut encore ajouter à ce pôle — ceux qui n'en sont
  # pas déjà membres. L'index unique de `team_memberships` interdit le doublon ;
  # le sélecteur évite d'avoir à le découvrir en cliquant.
  def self.ordered_addable_to(team)
    return ordered_all if team.blank? || team.new_record?

    where.not(id: TeamMembership.where(team_id: team.id).select(:human_id)).order(:name)
  end

  def self.ordered_all = order(:name)

  # Les personnes passées inactives restent rattachables à ce qui les
  # concerne encore (un compte courant à solder, par exemple). Seul le filtre
  # de statut tombe : les fiches supprimées restent cachées.
  def self.including_inactive = unscope(where: :status)

  def inactive?
    self.status == "inactive"
  end

  # L'IBAN ne s'affiche jamais en entier hors du formulaire : quatre derniers
  # caractères suffisent à reconnaître le compte sans l'exposer.
  def iban_masked
    return nil if iban.blank?

    "•••• #{iban.last(4)}"
  end

  # Le nom du titulaire du compte, quand il diffère de la personne payée.
  def iban_holder = iban_holder_name.presence || name

  # A un compte d'accès (User Devise) lié.
  def account?
    user.present?
  end

  # Peut recevoir un compte d'accès (un email est nécessaire et aucun compte
  # n'existe encore).
  def account_possible?
    email.present? && user.blank?
  end

  private

  def normalize_iban
    self.iban = iban.to_s.gsub(/\s+/, "").upcase.presence
  end

  # Un numéro illisible reste tel quel pour que la validation le signale.
  def normalize_phone
    self.phone = PhoneNumber.normalize(phone) || phone.to_s.strip.presence
  end

  def phone_must_be_valid
    return if phone.blank? || PhoneNumber.normalize(phone) == phone

    errors.add(:phone, "n'est pas un numéro valide (ex. 0470 12 34 56 ou +32 470 12 34 56)")
  end
end
