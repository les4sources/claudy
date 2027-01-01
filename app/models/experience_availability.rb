# == Schema Information
#
# Table name: experience_availabilities
#
#  id               :bigint           not null, primary key
#  available_on     :date
#  duration_minutes :integer
#  for_group        :boolean          default(FALSE), not null
#  max_participants :integer
#  notes            :string
#  starts_at        :string
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  experience_id    :bigint           not null
#
# Indexes
#
#  index_experience_availabilities_on_experience_id  (experience_id)
#
# Foreign Keys
#
#  fk_rails_...  (experience_id => experiences.id)
#
class ExperienceAvailability < ApplicationRecord
  STATUSES = %w[open full].freeze

  belongs_to :experience
  has_many :experience_bookings, dependent: :destroy

  before_validation :default_duration_from_experience

  validates :available_on, :starts_at, presence: true
  validates :duration_minutes, numericality: { greater_than: 0 }, allow_nil: true
  validates :max_participants, numericality: { greater_than: 0 }, allow_nil: true

  # Phase 4 de l'epic #25 : les blocs vivent entre 8h et 22h et ne se
  # chevauchent jamais pour une même activité. Sauf celui que l'équipe pose pour
  # un groupe : l'heure est convenue avec le porteur (`Activities::GroupSlot`).
  validate :within_opening_hours
  validate :no_overlap_with_siblings, unless: :for_group?

  scope :upcoming, -> { where("available_on >= ?", Date.current).order(:available_on, :starts_at) }
  # Ceux que les porteurs ont ouverts : les seuls à proposer au public.
  scope :opened, -> { where(for_group: false) }
  scope :for_date_range, ->(from, to) { where(available_on: from..to) }

  # Créneaux sur lesquels un utilisateur a le droit d'agir (créer une activité
  # sur un séjour — epic #55, Phase 6). MÊME mécanisme de cloisonnement que
  # `ExperienceBooking.for_user` : tout pour l'équipe et l'accueil, seulement
  # les créneaux de SES propres `Experience` pour un compte « accès restreint
  # aux activités » (cf. `User#restricted_to_own_activities?`). Centralisé ici
  # pour qu'un porteur restreint qui cible le créneau d'un autre porteur
  # obtienne un `nil` (jamais une création réussie hors périmètre).
  def self.for_user(user)
    # Toujours borné aux Experience VIVANTES : un créneau dont l'activité a été
    # supprimée (soft-delete, `has_soft_deletion default_scope: true`) ne doit
    # jamais être proposé — sinon `#label` fait `experience.name` sur `nil` et
    # plante le rendu de la modale séjour (epic #55 Phase 6). Même filtre que le
    # funnel `bookable_availabilities`.
    scope = joins(:experience).where(experiences: { deleted_at: nil })
    return scope if user.nil? || !user.restricted_to_own_activities?
    return scope.none if user.human_id.blank?

    scope.where(experience_id: Experience.carried_by(user.human_id))
  end

  # Les créneaux ouverts pendant une période, dans le périmètre de l'utilisateur
  # (outil MCP `disponibilites`). Les écrans du séjour n'en demandent plus.
  # La fenêtre du séjour suffit à borner la liste : l'équipe qui rattrape un
  # séjour PASSÉ doit retrouver ses créneaux passés. Seuls un séjour sans dates
  # (fenêtre ouverte) et un porteur restreint restent limités à l'à-venir.
  def self.assignable_between(user, from, to)
    scope = for_user(user).opened.includes(:experience)
    return scope.upcoming if from.blank? || to.blank?

    scope = scope.upcoming if user&.restricted_to_own_activities?
    scope.for_date_range(from, to).order(:available_on, :starts_at)
  end

  def ends_at
    return nil unless starts_at.present? && effective_duration.positive?
    h, m = starts_at.split(":").map(&:to_i)
    total = h * 60 + m + effective_duration
    "%02d:%02d" % [total / 60, total % 60]
  end

  def effective_duration
    duration_minutes || 0
  end

  def effective_max_participants
    max_participants || experience.max_participants
  end

  # Places réellement prises. Une activité REFUSÉE par le porteur ne prend
  # évidemment plus de place — elle était pourtant comptée ici, alors que le
  # scope `active` d'`ExperienceBooking` l'exclut déjà : un refus rendait le
  # créneau artificiellement plus plein qu'il n'était.
  # `ignoring` sert à l'édition : le nombre de participants d'une réservation ne
  # doit pas se compter lui-même quand on vérifie s'il tient dans le créneau.
  def booked_participants(ignoring: nil)
    scope = experience_bookings.where.not(status: %w[cancelled refused])
    scope = scope.where.not(id: ignoring) if ignoring
    scope.sum(:participants)
  end

  def available_spots(ignoring: nil)
    cap = effective_max_participants
    return nil if cap.nil?
    [cap - booked_participants(ignoring: ignoring), 0].max
  end

  def full?
    spots = available_spots
    spots&.zero?
  end

  # L'heure comme on l'écrit ici : « 14h », « 14h30 ».
  def time_label = starts_at.presence&.sub(/\A0?(\d+):(\d\d)\z/) { $2 == "00" ? "#{$1}h" : "#{$1}h#{$2}" }

  def label
    "#{experience.name} — #{available_on.strftime('%-d/%m')} à #{starts_at}"
  end

  # Bornes du bloc en minutes depuis minuit — nil si l'heure de début est
  # illisible (la validation de présence/format s'en charge par ailleurs).
  def starts_at_minutes
    Experiences::WeekCalendar.parse_time(starts_at)
  end

  def ends_at_minutes
    start = starts_at_minutes
    return nil if start.nil?

    start + effective_duration
  end

  private

  # Le bloc prend la durée de l'activité quand rien n'est précisé : c'est elle
  # qui pilote la taille des créneaux du calendrier hebdo.
  def default_duration_from_experience
    return if duration_minutes.present?
    return if experience.nil?

    self.duration_minutes = experience.block_duration_minutes
  end

  def within_opening_hours
    start = starts_at_minutes
    return if start.nil?

    finish = ends_at_minutes
    return if finish.nil?

    if start < Experiences::WeekCalendar::DAY_START_MINUTES || finish > Experiences::WeekCalendar::DAY_END_MINUTES
      errors.add(:starts_at, "doit tenir entre 8h et 22h")
    end
  end

  def no_overlap_with_siblings
    start = starts_at_minutes
    finish = ends_at_minutes
    return if start.nil? || finish.nil? || experience.nil? || available_on.nil?

    siblings = experience.experience_availabilities.where(available_on: available_on)
    siblings = siblings.where.not(id: id) if persisted?

    overlapping = siblings.any? do |sibling|
      sibling_start = sibling.starts_at_minutes
      sibling_end = sibling.ends_at_minutes
      next false if sibling_start.nil? || sibling_end.nil?
      # Un groupe parti laisse sa place.
      next false if sibling.for_group? && sibling.booked_participants.zero?

      start < sibling_end && sibling_start < finish
    end

    errors.add(:starts_at, "chevauche une disponibilité déjà posée") if overlapping
  end
end
