# Une opération diverse passée à la main (Michael, 2026-12-22).
#
# La règle de Claudy tient toujours : une écriture ne se saisit pas, elle est
# produite par un service à partir d'un document. L'opération diverse EST ce
# document, pour ce qui n'en a aucun autre : la régularisation de fin d'année
# (charges à reporter, produits acquis), son extourne au 1er janvier, un
# reclassement d'un compte d'attente, une provision. C'est le geste que le
# comptable faisait dans Winbooks à la clôture.
#
# Elle porte ce que l'écriture ne dit pas : QUI l'a passée, POURQUOI (le motif
# est obligatoire, une OD sans raison ne se relit pas dans six mois), la pièce
# qui la justifie, et l'écriture qu'elle extourne. Les lignes, elles, vivent
# dans l'écriture (`journal_entry`), au journal « Opérations diverses ».
#
# Une OD passée ne se modifie pas : elle se contre-passe ou s'extourne, comme
# toute écriture (`Accounting::PostManualEntry`, `Accounting::ExtourneManualEntry`).
# == Schema Information
#
# Table name: manual_entries
#
#  id              :bigint           not null, primary key
#  entry_date      :date             not null
#  label           :string           not null
#  reason          :text             not null
#  created_at      :datetime         not null
#  updated_at      :datetime         not null
#  extourne_of_id  :bigint
#  legal_entity_id :bigint           not null
#  user_id         :bigint
#
# Indexes
#
#  index_manual_entries_on_extourne_of_id   (extourne_of_id) UNIQUE WHERE (extourne_of_id IS NOT NULL)
#  index_manual_entries_on_legal_entity_id  (legal_entity_id)
#  index_manual_entries_on_user_id          (user_id)
#
# Foreign Keys
#
#  fk_rails_...  (extourne_of_id => journal_entries.id)
#  fk_rails_...  (legal_entity_id => legal_entities.id)
#  fk_rails_...  (user_id => users.id)
#
class ManualEntry < ApplicationRecord
  JOURNAL = "misc".freeze

  has_paper_trail

  belongs_to :legal_entity
  belongs_to :user, optional: true
  belongs_to :extourne_of, class_name: "JournalEntry", optional: true
  has_one :journal_entry, as: :source, dependent: :restrict_with_error
  has_one_attached :piece

  validates :entry_date, :label, :reason, presence: true

  scope :ordered, -> { order(entry_date: :desc, id: :desc) }

  # L'OD qui extourne celle-ci, quand elle existe.
  def extourne = journal_entry && ManualEntry.find_by(extourne_of_id: journal_entry.id)
  def extourne? = extourne_of_id.present?
  def reversal = journal_entry&.reversal
  def reversed? = reversal.present?
  def reference = journal_entry&.reference
  def total_cents = journal_entry&.debit_cents.to_i
end
