# == Schema Information
#
# Table name: payments
#
#  id                         :uuid             not null, primary key
#  amount_cents               :integer          default(0), not null
#  created_from_cash_entry    :boolean          default(FALSE), not null
#  deleted_at                 :datetime
#  paid_on                    :date
#  payment_method             :string
#  status                     :string
#  created_at                 :datetime         not null
#  updated_at                 :datetime         not null
#  booking_id                 :bigint
#  cash_entry_id              :bigint
#  coworking_pack_id          :bigint
#  space_booking_id           :bigint
#  stay_id                    :bigint
#  stripe_checkout_session_id :string
#  stripe_payment_intent_id   :string
#
# Indexes
#
#  index_payments_on_booking_id         (booking_id)
#  index_payments_on_cash_entry_id      (cash_entry_id)
#  index_payments_on_coworking_pack_id  (coworking_pack_id)
#  index_payments_on_id                 (id) UNIQUE
#  index_payments_on_space_booking_id   (space_booking_id)
#  index_payments_on_stay_id            (stay_id)
#
# Foreign Keys
#
#  fk_rails_...  (booking_id => bookings.id)
#  fk_rails_...  (cash_entry_id => cash_entries.id) ON DELETE => nullify
#  fk_rails_...  (coworking_pack_id => coworking_packs.id)
#  fk_rails_...  (space_booking_id => space_bookings.id)
#  fk_rails_...  (stay_id => stays.id)
#
class Payment < ApplicationRecord
  # notify ActiveRecord that the default sort order should be created_at
  self.implicit_order_column = :created_at

  # Stay-first (issue #26, Phase 2 puis Phase 4) : le séjour est devenu l'ANCRE
  # du paiement. Le booking n'est plus obligatoire — un séjour sans hébergement
  # (camping, espaces) n'en a pas. Il reste renseigné pour tout le canal
  # historique, et la colonne `booking_id` ne sera retirée que bien plus tard.
  belongs_to :booking, optional: true
  # Phase 4 (« verrouillage ») : le stay devient OBLIGATOIRE. On retire
  # `optional: true` pour réactiver la validation de présence par défaut de
  # `belongs_to` — un Payment sans stay_id est désormais invalide. Les données
  # legacy déjà persistées sans stay ne sont pas re-validées (pas de re-save),
  # et sont rattrapées par `rake payments:backfill_stay_from_booking`.
  #
  # Coworking (epic #126, Phase 1) : un paiement peut désormais s'ancrer sur un
  # `CoworkingPack` au lieu d'un séjour — le coworking n'est PAS un séjour.
  # L'invariant du verrouillage Phase 4 devient donc « stay_id OU
  # coworking_pack_id » : un paiement sans ancre reste invalide.
  belongs_to :stay, optional: true
  belongs_to :coworking_pack, optional: true

  # Provenance de facturation des espaces (facturation espaces → paiements).
  # Optionnel : seuls les Payment issus de la rake `space_bookings:billing_to_payments`
  # le portent. Sert de trace d'audit ET de clé d'idempotence de cette rake
  # (un seul Payment `paid` + un seul Payment `pending` par SpaceBooking).
  belongs_to :space_booking, optional: true

  # La ligne de banque (ou de caisse) qui prouve ce paiement (Michael,
  # 2026-10-22). Posée par `Stays::SyncBankPayments` quand une ligne est
  # ventilée sur le séjour : `created_from_cash_entry` si l'affectation l'a
  # créé, faux si elle a relié un paiement déjà encodé. Un paiement relié se
  # gère depuis la ligne, pas depuis la fiche séjour.
  belongs_to :cash_entry, optional: true

  # Miroir d'une Pizza Party Tranches de Vie (issue #339) : le paiement porte la
  # party pour que la ligne de paiement sache lier vers l'admin de l'autre app.
  # PAS de `dependent:` — la gem `soft_deletion` cascaderait alors sur cette
  # association et appellerait `update_all` sur un `has_one` (qui n'en a pas),
  # ce qui fait tomber tout soft-delete de paiement. Le détachement d'une party
  # supprime explicitement les deux enregistrements, dans le bon ordre.
  has_one :party_reservation

  monetize :amount_cents, allow_nil: false

  # Table de versions dédiée : la PK de Payment est un UUID, incompatible avec
  # `versions.item_id bigint` (issue #52). Voir `PaymentVersion`.
  has_paper_trail versions: { class_name: "PaymentVersion" }
  has_soft_deletion default_scope: true

  validates :amount, numericality: { greater_than: 0.0 }
  validates :payment_method, presence: true
  validate :anchored_on_stay_or_coworking_pack

  # Moyen de paiement des Pizza Party privées réglées sur Tranches de Vie
  # (issue #339). Un paiement qui le porte est un MIROIR : il ne se modifie ni
  # ne se supprime depuis la fiche séjour — on détache la party à la place.
  TRANCHESDEVIE_METHOD = "tranchesdevie".freeze

  # Payé VIA AIRBNB OU BOOKING (Michael 2026-10-18/19) : la plateforme encaisse
  # le client et reverse aux 4 Sources par versements groupés. Ni virement du
  # client, ni liquide, ni paiement en ligne Stripe. Un seul moyen pour les
  # deux plateformes ; les anciennes valeurs `airbnb` / `bookingdotcom` du
  # canal booking historique se lisent encore, et `payments:via_plateforme`
  # les ramène sur celui-ci.
  OTA_METHOD = "ota".freeze

  # Payé AVEC UN BON CADEAU (Michael, 2026-11-29, lot 2). Posé seulement par
  # `GiftVouchers::Redeem`, jamais choisi à la main : l'utilisation porte aussi
  # l'écriture qui solde la dette du bon. Il ne passe pas par la banque.
  GIFT_VOUCHER_METHOD = "gift_voucher".freeze

  def gift_voucher? = payment_method == GIFT_VOUCHER_METHOD

  # L'utilisation de bon qui a créé ce paiement.
  def gift_voucher_redemption
    GiftVoucherRedemption.find_by(payment_id: id) if gift_voucher?
  end
  LEGACY_OTA_METHODS = %w[airbnb bookingdotcom].freeze

  # Moyens proposés à la main sur la fiche séjour (ajout d'un paiement). La
  # carte n'y figure pas : elle est posée par le paiement en ligne du funnel.
  STAY_METHOD_OPTIONS = [
    ["Virement", "bank_transfer"], ["Liquide", "cash"], ["En ligne", "stripe"], ["Via Airbnb ou Booking", OTA_METHOD]
  ].freeze
  # À la correction, la carte reste choisissable : c'est le moyen d'un paiement
  # du funnel qu'on modifie.
  STAY_METHOD_OPTIONS_WITH_CARD = (STAY_METHOD_OPTIONS.take(3) + [["Carte", "card"]] + STAY_METHOD_OPTIONS.drop(3)).freeze

  # Les options de correction, plus le moyen ACTUEL s'il n'y figure pas (un
  # paiement « Booking.com » du canal historique). Sans lui, le <select> se
  # posait sur la première option et l'enregistrement changeait le moyen en
  # douce.
  def self.stay_method_options_for(current, label: nil)
    return STAY_METHOD_OPTIONS_WITH_CARD if current.blank? || STAY_METHOD_OPTIONS_WITH_CARD.any? { |_, value| value == current }

    STAY_METHOD_OPTIONS_WITH_CARD + [[label.presence || current, current]]
  end

  scope :paid, -> { where(status: "paid") }
  scope :pending, -> { where(status: "pending") }
  scope :refunded, -> { where(status: "refunded") }

  # Statuts de séjour qui valent « annulé » — source unique `Stay::CANCELED_STATUSES`
  # (`canceled` posé par l'app, `cancelled` par des imports).
  CANCELED_STAY_STATUSES = Stay::CANCELED_STATUSES
  # Séjours pas encore confirmés : aucun paiement n'y est dû.
  UNCONFIRMED_STAY_STATUSES = %w[pending pre_confirmed].freeze

  # Ce qui mérite d'apparaître dans le journal des paiements (Michael
  # 2026-08-20). Le journal sert à retrouver de l'ARGENT, pas des intentions :
  #   * un séjour pas encore confirmé (« en attente », ou « pré-confirmé » dont
  #     l'acompte est seulement demandé, Michael 2026-12-30) ne doit rien : même
  #     un paiement marqué payé y reste une écriture provisoire, on masque tout,
  #     et tout revient dès que le séjour est confirmé ;
  #   * un séjour annulé ne garde que ce qui a réellement été encaissé (c'est
  #     ce qu'il faudra rembourser ou retenir) ; ses paiements en attente n'ont
  #     plus d'objet.
  # Un paiement SANS séjour (coworking, canal booking historique) n'est jamais
  # masqué : la règle ne parle que des séjours.
  scope :journalable, lambda {
    left_joins(:stay)
      .where(<<~SQL.squish, canceled: CANCELED_STAY_STATUSES, unconfirmed: UNCONFIRMED_STAY_STATUSES)
        stays.id IS NULL
        OR (COALESCE(stays.status, '') NOT IN (:unconfirmed)
            AND (COALESCE(stays.status, '') NOT IN (:canceled)
                 OR payments.status = 'paid'))
      SQL
  }

  def paid?
    self.status == "paid"
  end

  def pending?
    self.status == "pending"
  end

  # Remboursé : l'argent est reparti. Le paiement sort de l'encaissé
  # (`scope :paid`) mais reste listé, pour que la compta voie l'historique.
  def refunded?
    self.status == "refunded"
  end

  # Miroir d'une Pizza Party Tranches de Vie : ni éditable ni supprimable ici.
  def tranchesdevie?
    payment_method == TRANCHESDEVIE_METHOD
  end

  # Supprimable depuis la fiche séjour (Michael 2026-10-15) : un virement
  # encodé deux fois ou sur le mauvais séjour doit pouvoir disparaître. Deux
  # exceptions, qui ont chacune leur propre chemin de sortie :
  #   * le miroir Tranches de Vie se retire en détachant la party ;
  #   * un paiement encaissé par Stripe se rembourse depuis Stripe — l'effacer
  #     ici laisserait l'argent reçu sans paiement en face.
  def deletable_from_stay?
    stay_id.present? && !tranchesdevie? && !gift_voucher? && stripe_payment_intent_id.blank? && !bank_linked?
  end

  # Relié à une ligne de trésorerie : ni modifiable ni supprimable depuis la
  # fiche séjour. On retire l'affectation de la ligne, et le paiement suit.
  def bank_linked?
    cash_entry_id.present?
  end

  # Date qui fait FOI pour l'affichage et le rapprochement bancaire : la date
  # d'encaissement saisie si elle l'a été, la date de saisie sinon. Tout
  # l'historique n'a que `created_at` — d'où le repli, qui évite un backfill.
  def effective_date
    paid_on || created_at.to_date
  end

  # Paiement repris de l'ancienne facturation des espaces par la rake
  # `space_bookings:billing_to_payments` (passée le 2026-07-21) : l'ancienne
  # réservation d'espace ne connaissait pas la date du paiement, donc sa date
  # de saisie (le 21/07) n'est pas une date d'encaissement. On l'affiche
  # « Date non disponible » tant qu'aucune vraie date n'a été saisie (Michael
  # 2026-10-15).
  def date_unknown?
    space_booking_id.present? && paid_on.blank?
  end

  private

  # Un paiement doit toujours savoir CE QU'IL PAIE : un séjour, ou un pack de
  # coworking. Jamais rien, jamais les deux.
  def anchored_on_stay_or_coworking_pack
    return if stay_id.present? ^ coworking_pack_id.present?

    if stay_id.present?
      errors.add(:base, "Un paiement ne peut pas porter à la fois un séjour et un pack de coworking")
    else
      errors.add(:stay, "doit être renseigné (ou un pack de coworking)")
    end
  end
end
