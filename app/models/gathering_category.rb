# == Schema Information
#
# Table name: gathering_categories
#
#  id                       :bigint           not null, primary key
#  actions_enabled          :boolean          default(TRUE), not null
#  agenda_enabled           :boolean          default(TRUE), not null
#  color                    :string           not null
#  default_duration_minutes :integer
#  default_start_time       :time
#  deleted_at               :datetime
#  kind                     :string           default("gathering"), not null
#  name                     :string           not null
#  notes_enabled            :boolean          default(TRUE), not null
#  report_enabled           :boolean          default(TRUE), not null
#  created_at               :datetime         not null
#  updated_at               :datetime         not null
#
class GatheringCategory < ApplicationRecord
  # Les options de la page d'un rassemblement, activées type par type (Michael,
  # 2026-11-29) : un conseil a son ordre du jour en quatre temps, un chantier
  # ses actions, un autre moment seulement ses notes. Tout est activé par
  # défaut. Une option coupée masque sa section, sauf sur un rassemblement qui
  # y a déjà du contenu (`Gathering#shows?`) : rien ne disparaît.
  OPTIONS = {
    agenda: {
      column: :agenda_enabled,
      label: "Atelier, informations, triages, décisions",
      short: "Ordre du jour en 4 temps",
      hint: "L'ordre du jour en quatre temps, les notes prises par point et les décisions prises. Le mode des conseils."
    },
    actions: {
      column: :actions_enabled,
      label: "Actions",
      short: "Actions",
      hint: "Ce qui est à faire et qui s'en charge. Pour les chantiers et les réunions opérationnelles."
    },
    notes: {
      column: :notes_enabled,
      label: "Notes collaboratives",
      short: "Notes",
      hint: "Un espace de prise de notes, que chacun écrit directement sur la page du rassemblement."
    },
    report: {
      column: :report_enabled,
      label: "Compte-rendu",
      short: "Compte-rendu",
      hint: "Ce qui s'est dit, rédigé pendant ou après le moment."
    }
  }.freeze

  # La nature de ce que la catégorie met à l'agenda (Michael, 2026-12-22) : on y
  # note aussi des choses qui ne sont pas des rassemblements. Elle décide de
  # l'affichage (`Agenda::GatheringQuarter`) et de ce qui compte comme
  # « prochain moment » (`Gathering.meetings`).
  KINDS = {
    "gathering" => { label: "Rassemblement", plural: "Rassemblements",
                     hint: "Réunion, chantier, souper : on s'y retrouve. En couleur pleine dans l'agenda." },
    "absence" => { label: "Absence ou garde", plural: "Absences et gardes",
                   hint: "Vacances d'une famille, tour de garde : qui est là ou pas. En filet pâle." },
    "holiday" => { label: "Calendrier scolaire", plural: "Calendrier scolaire",
                   hint: "Congés scolaires, jours fériés : le décor. Teinte la date." }
  }.freeze

  has_many :gatherings, dependent: :nullify

  has_paper_trail
  has_soft_deletion default_scope: true

  validates :name, :color, presence: true
  validates :default_duration_minutes,
            numericality: { greater_than: 0 },
            allow_nil: true

  validates :kind, inclusion: { in: KINDS.keys }

  scope :ordered, -> { order(:name) }

  def kind_label = KINDS.fetch(kind)[:label]

  def variable_time?
    default_start_time.nil?
  end

  def option_enabled?(option)
    public_send(OPTIONS.fetch(option)[:column])
  end

  def enabled_options
    OPTIONS.keys.select { |option| option_enabled?(option) }
  end
end
