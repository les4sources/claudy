# Une note de frais — ou une note de mission (epic #241).
#
# Un seul modèle pour les deux (décision 1) : une note de mission est une note
# de frais dont les lignes sont des kilomètres. `kind` sépare les formulaires et
# les séquences de pièces ; le cycle de vie, l'écriture et le circuit de
# paiement sont les mêmes.
#
# Le cycle : `recorded` (la compta a encodé la feuille papier) → `processing`
# (la pièce a son numéro, l'écriture est au grand livre, la note attend son
# virement) → `paid`. Et `rejected`, avec son motif, pour une note qu'on refuse.
#
# Ce qui compte ici, c'est ce qui se fige et quand. Tant que la note est
# `recorded`, tout se corrige. Au passage en `processing`, la référence est
# attribuée pour de bon et l'écriture existe : la note devient un document
# comptable, et un document comptable ne se réécrit pas — il se contre-passe.
# == Schema Information
#
# Table name: expense_reports
#
#  id               :bigint           not null, primary key
#  deleted_at       :datetime
#  kind             :string           default("expenses"), not null
#  notes            :text
#  paid_notified_at :datetime
#  paid_on          :date
#  posted_at        :datetime
#  processed_on     :date
#  reference        :string
#  rejection_reason :text
#  sequence_number  :integer
#  status           :string           default("recorded"), not null
#  submitted_on     :date
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  created_by_id    :bigint
#  fiscal_year_id   :bigint
#  human_id         :bigint           not null
#  legal_entity_id  :bigint           not null
#
# Indexes
#
#  index_expense_reports_on_created_by_id    (created_by_id)
#  index_expense_reports_on_deleted_at       (deleted_at)
#  index_expense_reports_on_fiscal_year_id   (fiscal_year_id)
#  index_expense_reports_on_human_id         (human_id)
#  index_expense_reports_on_legal_entity_id  (legal_entity_id)
#  index_expense_reports_on_reference        (reference) UNIQUE
#  index_expense_reports_on_sequence         (fiscal_year_id,kind,sequence_number) UNIQUE
#  index_expense_reports_on_status           (status)
#
# Foreign Keys
#
#  fk_rails_...  (created_by_id => users.id)
#  fk_rails_...  (fiscal_year_id => fiscal_years.id)
#  fk_rails_...  (human_id => humans.id)
#  fk_rails_...  (legal_entity_id => legal_entities.id)
#
class ExpenseReport < ApplicationRecord
  KINDS = %w[expenses mileage].freeze
  KIND_LABELS = {
    "expenses" => "Note de frais",
    "mileage" => "Note de mission"
  }.freeze

  # Le préfixe de la pièce comptable, par type (décision 4). Chaque type tient
  # sa propre séquence : `NF-2026-014` et `NM-2026-003` coexistent sans se
  # marcher dessus.
  REFERENCE_PREFIXES = {
    "expenses" => "NF",
    "mileage" => "NM"
  }.freeze

  STATUSES = %w[recorded processing paid rejected].freeze
  STATUS_LABELS = {
    "recorded" => "Enregistrée",
    "processing" => "En traitement",
    "paid" => "Payée",
    "rejected" => "Rejetée"
  }.freeze

  # Les couleurs disent le reste à faire : gris = encodée, ambre = en attente de
  # virement, teal = réglée, rouge = refusée.
  STATUS_BADGE_CLASSES = {
    "recorded" => "bg-gray-100 text-gray-700",
    "processing" => "bg-amber-100 text-amber-800",
    "paid" => "bg-teal-100 text-teal-800",
    "rejected" => "bg-red-100 text-red-700"
  }.freeze

  # Les attributs qui décrivent la DÉPENSE. Une fois la pièce émise, ils ne
  # bougent plus. Le statut, les dates de paiement et les traces d'envoi, eux,
  # continuent d'avancer — c'est tout ce que la vie d'après autorise.
  FROZEN_ATTRIBUTES = %w[kind human_id legal_entity_id submitted_on notes reference
                         sequence_number fiscal_year_id].freeze

  include Commentable
  # Ce que la maison doit à quelqu'un (epic #240, phase 4). C'est ce contrat qui
  # fait entrer la note dans la file « À payer » et dans le rapprochement
  # bancaire, sans que ni l'un ni l'autre aient à connaître les notes de frais.
  include Payable

  has_paper_trail
  has_soft_deletion default_scope: true

  belongs_to :human
  belongs_to :legal_entity
  belongs_to :fiscal_year, optional: true
  belongs_to :created_by, class_name: "User", optional: true

  has_many :expense_lines, -> { ordered }, dependent: :destroy, inverse_of: :expense_report
  has_many :journal_entries, as: :source, dependent: :restrict_with_error
  # `cash_allocations` (le `document` polymorphique) vient du concern `Payable` :
  # c'est ce lien qui fait passer la note en `paid`.

  accepts_nested_attributes_for :expense_lines, allow_destroy: true,
                                                reject_if: ->(attrs) { attrs["label"].blank? && attrs["amount"].blank? && attrs["distance_km"].blank? }

  validates :kind, inclusion: { in: KINDS }
  validates :status, inclusion: { in: STATUSES }
  validates :rejection_reason, presence: { message: "est obligatoire pour rejeter une note" },
                               if: -> { status == "rejected" }
  validate :frozen_once_processed, on: :update

  scope :recent_first, -> { order(Arel.sql("COALESCE(submitted_on, created_at::date) DESC"), id: :desc) }
  scope :of_kind, ->(kind) { where(kind: kind) }
  scope :with_status, ->(status) { where(status: status) }
  scope :for_human, ->(human_id) { where(human_id: human_id) }
  scope :in_period, ->(from, to) { where(submitted_on: from..to) }
  scope :to_pay, -> { where(status: "processing") }

  def kind_label = KIND_LABELS.fetch(kind, kind)
  def status_label = STATUS_LABELS.fetch(status, status)
  def status_badge_classes = STATUS_BADGE_CLASSES.fetch(status, "bg-gray-100 text-gray-700")
  def reference_prefix = REFERENCE_PREFIXES.fetch(kind, "NF")

  def recorded?   = status == "recorded"
  def processing? = status == "processing"
  def paid?       = status == "paid"
  def rejected?   = status == "rejected"
  def posted?     = journal_entries.any?
  def mileage?    = kind == "mileage"

  # Le total vient TOUJOURS des lignes : aucune colonne ne le duplique, donc
  # aucune colonne ne peut le contredire. Sur une note figée, les lignes le sont
  # aussi — la somme ne bouge plus d'elle-même.
  def total_cents = expense_lines.sum(:amount_cents)

  def total_money = Money.new(total_cents, "EUR")

  # Tant que la note n'est pas passée en traitement, tout se corrige. Après,
  # plus rien : la pièce est au grand livre.
  def editable? = recorded?

  # Ce qui a déjà été affecté à cette note depuis la trésorerie. C'est ce qui
  # décidera du passage en `paid` (phase 3) ; la phase 1 s'en sert pour dire à
  # l'écran où en est le règlement.
  def settled_cents = cash_allocations.sum(:amount_cents).abs

  # L'écriture d'achat de la note — celle qui porte la dette au 440000.
  def journal_entry = journal_entries.find { |entry| entry.journal == "purchases" }

  def label
    "#{kind_label} #{reference.presence || "##{id}"} — #{human&.name}"
  end

  # --- Contrat `Payable` (epic #241, phase 3) ---------------------------------
  #
  # Une note de frais se paie à une PERSONNE, pas à un fournisseur : l'IBAN vient
  # donc de `humans.iban` (décision 7), pas du tiers comptable. Le tiers, lui,
  # reste ce que porte l'écriture au `440000`.

  def payable_amount_cents = total_cents
  def payable_beneficiary = human&.name.presence || "Membre ##{human_id}"
  def payable_iban = human&.iban
  def payable_communication = reference.presence || "##{id}"
  def payable_reference = reference.presence || "##{id}"
  def payable_label = "#{kind_label} #{payable_reference}"
  def payable_path = comment_path

  # Lecture SEULE : on ne crée pas un tiers en affichant une file. Le tiers est
  # créé au moment où on en a vraiment besoin — à la passation en traitement et
  # au paiement, par `ThirdParty.for_human!`.
  def payable_third_party
    return nil if human_id.blank?

    @payable_third_party ||= ThirdParty.find_by(human_id: human_id)
  end

  # Qui est prévenu d'un commentaire (epic #242, phase 3) : le bénéficiaire —
  # c'est de SON argent qu'on parle — et la coordination comptable, qui traite.
  # Une question posée dans le vide ne sert à rien.
  def comment_recipients
    ([human&.user] + NotificationSettingsController.accounting_users.to_a).compact.uniq
  end

  def comment_label = label

  def comment_path
    Rails.application.routes.url_helpers.finance_expense_report_path(self)
  end

  # Le prochain numéro de séquence pour un exercice et un type. L'appelant a
  # verrouillé l'exercice avant d'arriver ici (patron `PostDocument#next_number`) :
  # sans verrou, deux passations concurrentes prennent le même numéro et l'index
  # unique en fait échouer une au hasard.
  #
  # Les soft-deletées comptent : un numéro attribué ne se réattribue jamais,
  # sinon la séquence ment sur ce qui a existé.
  def self.next_sequence_number(fiscal_year_id:, kind:)
    highest = with_deleted do
      where(fiscal_year_id: fiscal_year_id, kind: kind).maximum(:sequence_number)
    end
    highest.to_i + 1
  end

  # Chaque structure tient sa propre séquence (index par exercice), mais la
  # référence est unique dans toute l'app : la première note de la SSI ne peut
  # pas reprendre le `NF-2026-001` de la Fondation (Sentry CLAUDY-8S). D'où la
  # marque de l'entité, quand elle en a une : `NF-SSI-2026-001`.
  def self.format_reference(prefix:, year:, number:, entity_tag: nil)
    [prefix, entity_tag.presence, year, format('%03d', number)].compact.join("-")
  end

  # Le bénéficiaire apprend que sa note est payée (epic #242, phase 3). Posé sur
  # le MODÈLE et non sur le service de paiement en espèces : l'epic #241 phase 3
  # ajoutera un second chemin vers `paid` (le rapprochement bancaire), et une
  # notification accrochée à un seul des deux chemins manquerait l'autre.
  after_update_commit :notify_paid, if: :saved_change_to_paid_status?

  private

  def saved_change_to_paid_status?
    before, after = saved_change_to_status
    after == "paid" && before != "paid"
  end

  # Deux choses partent au passage en `paid`, et elles ne disent pas la même :
  # la notification in-app (epic #242) signale l'événement dans Claudy ;
  # l'email métier (epic #241, phase 3) porte le DÉTAIL — les lignes, la date de
  # paiement — à quelqu'un qui ne se connectera peut-être jamais. `paid_notified_at`
  # trace l'envoi pour qu'un aller-retour de statut ne le rejoue pas.
  def notify_paid
    Notifications::ExpenseReportPaid.call(self) unless already_notified_paid?
    deliver_paid_email
  end

  # Un aller-retour de statut (on défait le rapprochement, on le refait) repasse
  # par `paid` : sans cette garde, le bénéficiaire recevrait une seconde fois
  # « ta note a été payée » pour le même argent.
  def already_notified_paid?
    Notification.where(notifiable: self, kind: "expense_report_paid").exists?
  end

  def deliver_paid_email
    return if paid_notified_at.present?
    return if human&.email.blank?

    ExpenseReportMailer.paid(self).deliver_later
    update_column(:paid_notified_at, Time.current)
  end

  # Une note passée en traitement porte un numéro de pièce et une écriture :
  # changer son bénéficiaire ou son entité ferait mentir l'une des deux sans que
  # rien ne le signale. La correction passe par la contre-passation.
  def frozen_once_processed
    return if %w[recorded rejected].include?(status_was)
    return if (changed & FROZEN_ATTRIBUTES).empty?

    errors.add(:base,
               "Cette note est #{STATUS_LABELS.fetch(status_was, status_was).downcase} — " \
               "sa pièce comptable existe. Contre-passe l'écriture pour la corriger.")
  end
end
