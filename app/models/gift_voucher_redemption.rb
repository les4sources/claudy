# Une utilisation d'un bon cadeau (Michael, 2026-11-29, lot 2) : un montant pris
# sur le bon pour payer un séjour ou un pack de coworking.
#
# Elle porte le `Payment` qu'elle a créé (moyen `gift_voucher`) et l'écriture
# d'opérations diverses qui solde la dette du bon (489100) contre les recettes.
# On ne la modifie pas : on l'annule (`GiftVouchers::CancelRedemption`), ce qui
# supprime le paiement et contre-passe l'écriture.
class GiftVoucherRedemption < ApplicationRecord
  has_paper_trail
  has_soft_deletion default_scope: true

  belongs_to :gift_voucher
  belongs_to :stay, optional: true
  belongs_to :coworking_pack, optional: true
  belongs_to :payment, optional: true
  belongs_to :journal_entry, optional: true
  belongs_to :user, optional: true

  validates :amount_cents, numericality: { only_integer: true, greater_than: 0 }
  validates :redeemed_on, presence: true
  validate :pays_one_thing

  scope :ordered, -> { order(:redeemed_on, :created_at) }

  def amount_label = GiftVoucher.amount_label(amount_cents)

  # Ce que l'utilisation a payé, pour l'affichage.
  def target_label
    if stay_id.present?
      "Séjour ##{stay_id}"
    else
      "Coworking ##{coworking_pack_id}"
    end
  end

  private

  def pays_one_thing
    return if stay_id.present? ^ coworking_pack_id.present?

    errors.add(:base, "Une utilisation paie un séjour OU un pack de coworking.")
  end
end
