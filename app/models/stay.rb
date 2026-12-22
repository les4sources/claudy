# == Schema Information
#
# Table name: stays
#
#  id                         :bigint           not null, primary key
#  activity_email_sent_at     :datetime
#  activity_selection_token   :string
#  adults                     :integer
#  arrival_date               :date
#  arrival_time               :string
#  balance_reminder_sent_at   :datetime
#  category                   :string
#  children                   :integer
#  confirmation_email_sent_at :datetime
#  deleted_at                 :datetime
#  departure_date             :date
#  departure_time             :string
#  dogs_count                 :integer          default(0), not null
#  invoice_status             :string
#  legacy_origin              :string
#  linen_included             :boolean          default(FALSE), not null
#  payment_status             :string           default("pending"), not null
#  price_override_cents       :integer
#  referral                   :string
#  source                     :string           default("reservation"), not null
#  status                     :string
#  token                      :string
#  total_amount_cents         :integer          default(0), not null
#  transfer_notified_at       :datetime
#  transfer_notified_cents    :integer
#  created_at                 :datetime         not null
#  updated_at                 :datetime         not null
#  customer_id                :bigint           not null
#
# Indexes
#
#  index_stays_on_activity_selection_token   (activity_selection_token)
#  index_stays_on_customer_id                (customer_id)
#  index_stays_on_invoice_status_present     (invoice_status) WHERE (invoice_status IS NOT NULL)
#  index_stays_on_legacy_origin_unique_live  (legacy_origin) UNIQUE WHERE ((legacy_origin IS NOT NULL) AND (deleted_at IS NULL))
#  index_stays_on_referral                   (referral) WHERE (referral IS NOT NULL)
#  index_stays_on_source                     (source)
#  index_stays_on_token                      (token) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (customer_id => customers.id)
#
class Stay < ApplicationRecord
  include Commentable

  # Canal d'attribution (Q9 / AC-T2-22). DISTINCT de `legacy_origin` (clé
  # d'import/dédup de la migration legacy). Tout Stay créé via /reservation
  # porte la valeur par défaut "reservation".
  SOURCES = %w[reservation tally_legacy ota manual].freeze

  # Canaux d'attribution qu'un admin peut POSER depuis le CRUD Séjour (epic #81,
  # Phase 3). `reservation` (funnel public natif) et `tally_legacy` (import) sont
  # automatiques — jamais choisis à la main. On borne donc le `<select>` du form
  # à la saisie manuelle et à l'OTA (parité avec le canal Booking direct). Le
  # modèle, lui, continue d'accepter toute valeur de `SOURCES` (édition d'un
  # séjour issu d'un canal automatique : sa source d'origine est préservée).
  ADMIN_SELECTABLE_SOURCES = %w[manual ota].freeze

  # Apporteurs connus (Michael, 2026-10-18) : la clé est celle du lien
  # `/reservation?ref=<clé>` que le partenaire publie. LISTE FERMÉE : une valeur
  # inconnue dans l'URL est ignorée — un visiteur ne peut pas inventer un
  # apporteur en tapant l'adresse. Ajouter un partenaire = une ligne ici.
  # DISTINCT de `source` : un séjour apporté par Semisto passe par le funnel,
  # son canal reste `reservation`.
  #
  #   label — son nom à l'écran ;
  #   rate  — sa commission, en part de l'HÉBERGEMENT seul (décision Michael du
  #           2026-10-18 pour Semisto : 10 %). SEUL endroit où vit le taux : le
  #           calcul (`Stays::ReferralCommission`), la fiche, l'index et le MCP
  #           le lisent ici.
  REFERRALS = {
    "semisto" => { label: "Semisto", rate: BigDecimal("0.10") }
  }.freeze

  # Statut de FACTURE du séjour (Michael 2026-09-02). Même vocabulaire que les
  # colonnes homonymes de `Booking` / `SpaceBooking`, pour que la file de
  # facturation n'ait qu'un seul jeu de valeurs à connaître :
  #   nil / ""    → aucune facture demandée (la grande majorité) ;
  #   "requested" → Malau a coché « facture à fournir » ; c'est la file de Manon ;
  #   "sent"      → Manon a facturé.
  # Nullable : tout l'historique et tout séjour ordinaire n'en portent pas.
  INVOICE_STATUSES = {
    "requested" => "À fournir",
    "sent"      => "Facturée"
  }.freeze

  # Statut de paiement du séjour (epic #26, Phase 1). Le séjour devient l'ancre
  # de paiement ; Booking garde le sien tant que la colonne existe.
  PAYMENT_STATUSES = %w[pending partially_paid paid].freeze

  # Statuts qu'un admin peut POSER à la création d'un séjour (epic #66, Phase 1).
  # `status` reste une chaîne libre au niveau modèle (valeurs : pending /
  # pre_confirmed / confirmed / canceled) ; on borne seulement ce que le CRUD
  # admin accepte de créer — jamais un `canceled` par le formulaire de création,
  # et jamais un `pre_confirmed` non plus : il ne se POSE pas, il se GAGNE.
  #
  # `pre_confirmed` (issue #215, 2026-08-31) : le Pôle Accueil a regardé la
  # demande, l'accepte et a demandé l'acompte. État d'attente de paiement, entre
  # `pending` (demande non regardée) et `confirmed` (acompte encaissé). Il naît
  # uniquement de `Stays::PreConfirmer` — d'où son absence de cette liste.
  STATUSES_ADMIN_CREATABLE = %w[pending confirmed].freeze

  # Statuts qui valent « annulé » (Michael 2026-09-05). L'app POSE `canceled`
  # (orthographe des réservables et des filtres du calendrier) ; `cancelled`
  # survit dans l'historique importé et reste reconnu en LECTURE. Tout filtre
  # « hors séjours annulés » passe par cette constante — un `%w[cancelled]` seul
  # laissait passer un séjour annulé depuis l'UI (relances, invitations).
  CANCELED_STATUSES = %w[canceled cancelled].freeze

  # Statuts qui BLOQUENT le calendrier (décision Michael 2026-09-08). SOURCE
  # UNIQUE du veto de disponibilité : tout filtre qui répond à « ces dates
  # sont-elles prises ? » passe par ici — `Lodging#available_between?`,
  # `Space#available_on?`, les capacités plein air, le funnel public et les
  # grilles de composition admin.
  #
  # POURQUOI `pre_confirmed` EN FAIT PARTIE. Jusqu'ici seul `confirmed` bloquait,
  # au motif que « tant que l'acompte n'est pas là, les dates ne sont pas
  # garanties ». En pratique cela laissait le Pôle Accueil pré-confirmer DEUX
  # demandes sur les mêmes dates, puis les confirmer toutes les deux : l'acompte
  # du second client arrivait sur un gîte déjà pris. Une demande pré-confirmée
  # est un engagement de l'équipe — elle tient les dates jusqu'à ce que le séjour
  # soit confirmé, refusé ou annulé.
  #
  # CE QUI RESTE VOLONTAIREMENT HORS DE CETTE CONSTANTE : tout ce qui compte de
  # l'ARGENT ou de l'activité RÉALISÉE (écrans Rapports — `occupancy_rate`,
  # `revenues`, `bookings_for_date_range`, les barres mensuelles des
  # décorateurs). Un séjour pré-confirmé occupe le calendrier ; il n'a rien
  # encaissé et n'a donc rien à faire dans un chiffre d'affaires.
  #
  # ⚠️ Le veto lit le statut des RÉSERVABLES, pas celui du séjour :
  # `Stays::PreConfirmer` et `Stays::QuickStatusUpdater` PROPAGENT le statut du
  # séjour à ses bookables — sans cette propagation, la constante ne servirait
  # à rien.
  BLOCKING_STATUSES = %w[confirmed pre_confirmed].freeze

  # Statuts qu'un admin peut POSER d'un clic depuis la fiche du séjour
  # (`Stays::QuickStatusUpdater`) : les deux statuts vivants + l'annulation.
  # L'annulation n'est jamais proposée à la CRÉATION (cf. ci-dessus).
  STATUSES_QUICK_SETTABLE = (STATUSES_ADMIN_CREATABLE + %w[canceled]).freeze

  # Catégorie de séjour (Michael 2026-07-21). Clé STABLE anglaise persistée en
  # base → libellé FR à l'affichage. Nullable au niveau modèle : tout
  # l'historique importé n'a pas de catégorie, et le funnel public la laisse
  # optionnelle. L'ORDRE de ce hash pilote l'ordre des `<select>` (admin + public).
  CATEGORIES = {
    "wedding"          => "Mariage",
    "training"         => "Formation/Initiation",
    "friends"          => "Groupe d'amis",
    "family"           => "Famille",
    "couple"           => "Couple",
    "team_building"    => "Team building",
    "collective"       => "Collectif",
    "retreat"          => "Mise au vert",
    "workshop_retreat" => "Retraite/Stage",
    "birthday"         => "Fête d'anniversaire",
    "les4sources"      => "Les 4 Sources",
    "meeting"          => "Réunion",
    "other"            => "Autre"
  }.freeze

  # Catégorie interne — jamais proposée au public (le funnel B2C ne doit pas
  # laisser un client s'auto-attribuer un séjour « maison »).
  PRIVATE_CATEGORIES = %w[les4sources].freeze

  # Catégories exposées au funnel public (toutes sauf les catégories internes),
  # dans l'ordre d'affichage de `CATEGORIES`.
  def self.public_categories
    CATEGORIES.except(*PRIVATE_CATEGORIES)
  end

  # Nom du séjour dans le titre d'une notification de commentaire (epic #242,
  # phase 2) : « … a commenté le séjour de Martin, du 3 au 7 mars ».
  def comment_label
    who   = customer&.display_name.presence
    dates = arrival_date.present? ? " du #{I18n.l(arrival_date, format: :short)}" : ""

    who.present? ? "le séjour de #{who}#{dates}" : "le séjour#{dates}"
  end

  belongs_to :customer
  has_many :stay_items, dependent: :destroy
  # Demandes de modification par le client (issue #133). Elles ne modifient
  # JAMAIS le séjour tant qu'elles ne sont pas approuvées par l'équipe.
  has_many :stay_change_requests, dependent: :destroy
  has_many :experience_bookings, dependent: :destroy
  # Note publique du séjour (visible client) — ActionText, PAS de colonne. Consolide
  # à la fusion les `public_notes` des bookables + des stays sources (epic notes).
  has_rich_text :public_notes
  # Note INTERNE (jamais visible du client) — ActionText depuis l'issue #313. Elle
  # vivait dans la colonne `stays.notes`, supprimée par la même migration : deux
  # emplacements pour la même note finissent toujours par diverger.
  #
  # ATTENTION `touch:` — `ActionText::RichText belongs_to :record, touch: true`.
  # Enregistrer la note TOUCHE donc `stays.updated_at`. Ce qui ne doit pas le faire
  # (le rapatriement automatique de `Stays::MergeOriginNotes`) passe explicitement
  # par `Stay.no_touching`.
  #
  # `store_if_blank: false` : une note vidée EFFACE son enregistrement au lieu de
  # laisser en base une ligne au corps nul, qui n'est ni une note ni rien. Les
  # séjours sans note interne — l'immense majorité — n'ont donc aucune ligne.
  has_rich_text :internal_notes, store_if_blank: false
  # Note COMPTABLE (Michael, 2026-10-19) : même système que la note interne. Le
  # Pôle Accueil y donne de quoi établir la facture, la compta y note quand
  # c'est facturé. Jamais visible du client.
  has_rich_text :accounting_notes, store_if_blank: false
  # Repas (epic #66, Phase 3) : rattachés en direct (pas d'occupation calendrier),
  # sur le modèle d'`experience_bookings`.
  has_many :meal_orders, dependent: :destroy
  # Draps (epic #260, phase 2) : option facturée par LIT, sans occupation
  # calendrier — rattachée en direct comme les repas, pas via `StayItem`.
  has_many :linen_orders, dependent: :destroy
  # Pizza Party privées payées sur Tranches de Vie (issue #339) : rattachées à la
  # main, sans occupation calendrier — comme les repas et les draps. Elles
  # s'ajoutent au total du séjour pour que la facture le reflète.
  has_many :party_reservations, dependent: :destroy
  # Consommations du bar notées par le groupe sur sa feuille (Michael,
  # 2026-10-13) : sans occupation calendrier, comme les draps. Elles comptent
  # dans le total, donc dans la facture du séjour.
  has_many :bar_consumptions, dependent: :destroy
  # Bons cadeaux utilisés sur le séjour (Michael, 2026-11-29, lot 2).
  has_many :gift_voucher_redemptions
  # Services annexes (Michael, 2026-10-23) : prêt d'un set de disc-golf…, un
  # libellé et un montant par ligne, ajoutés au total comme le bar.
  has_many :service_lines, class_name: "StayServiceLine", dependent: :destroy

  # Souhaits d'activités à placer, et cautions (Michael, 2026-12-22) : ni les
  # uns ni les autres ne comptent dans le total.
  has_many :activity_wishes, class_name: "StayActivityWish", dependent: :destroy
  has_many :cautions, class_name: "StayCaution", dependent: :destroy
  # Photos de la feuille de bar rendue par le groupe : la pièce justificative
  # des lignes ci-dessus, consultable pendant l'encodage.
  has_many_attached :bar_sheet_photos

  has_paper_trail
  has_soft_deletion default_scope: true

  monetize :total_amount_cents
  # Prix libre / override du séjour (epic #81, Phase 3) : nullable — vide = devis.
  monetize :price_override_cents, allow_nil: true

  before_create :generate_activity_token
  before_create :generate_token

  validates :source, inclusion: { in: SOURCES, message: "Canal d'attribution invalide" }
  # Défense en profondeur : le contrôleur rejette déjà le négatif, mais aucun
  # chemin (import, console, futur canal) ne doit pouvoir imposer un prix < 0.
  validates :price_override_cents, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validates :payment_status, inclusion: { in: PAYMENT_STATUSES, message: "Statut de paiement invalide" }
  # Chaîne vide tolérée : c'est ce que renvoie un `<select>` laissé sur son
  # option neutre, et elle vaut « pas de facture » exactement comme nil.
  validates :invoice_status, inclusion: { in: INVOICE_STATUSES.keys + [""], message: "Statut de facture invalide" }, allow_nil: true
  # Catégorie : nil permis (historique + funnel optionnel), toute valeur posée
  # doit appartenir à la liste stable.
  validates :category, inclusion: { in: CATEGORIES.keys, message: "Catégorie invalide" }, allow_nil: true
  validates :referral, inclusion: { in: REFERRALS.keys, message: "Apporteur inconnu" }, allow_nil: true
  validates :token, uniqueness: true, allow_nil: true

  scope :current_and_future, -> { where("departure_date >= ?", Date.today).order(arrival_date: :asc) }
  # Variante de `current_and_future` qui RATTRAPE les séjours sans date de
  # départ (Michael 2026-07-26). Depuis la suppression du filtre « Tous » de
  # l'index, un séjour n'est visible que via « À venir » ou « Passés » : sans ce
  # OR, un séjour sans date ne serait dans AUCUN des deux et deviendrait
  # inatteignable, y compris par la recherche (qui se compose sur ces scopes).
  # Il n'y en a aucun en base aujourd'hui — c'est un garde-fou, pas un correctif.
  scope :upcoming_or_undated, lambda {
    where("departure_date >= ? OR departure_date IS NULL", Date.today)
      .order(Arel.sql("arrival_date ASC NULLS LAST, id DESC"))
  }
  scope :past, -> { where("departure_date < ?", Date.today).order(arrival_date: :desc) }
  scope :from_source, ->(value) { value.present? ? where(source: value) : all }
  scope :recent, -> { order(created_at: :desc) }
  scope :referred_by, ->(key) { where(referral: key) }

  # Clé d'apporteur reconnue dans une valeur brute (paramètre `ref` d'une URL),
  # ou nil. Tolère la casse et les espaces, rien d'autre.
  def self.referral_key(raw)
    key = raw.to_s.strip.downcase
    REFERRALS.key?(key) ? key : nil
  end

  def referral_label
    REFERRALS.dig(referral, :label)
  end

  # La note interne porte-t-elle quelque chose ? `internal_notes` construit un
  # `ActionText::RichText` à la volée quand il n'y en a pas : tester sa simple
  # présence renverrait toujours `true`. On lit donc le TEXTE, qui est aussi la
  # seule façon de reconnaître l'éditeur « vide » (`<div><br></div>`).
  def internal_note?
    internal_note_text.present?
  end

  # Texte brut de la note interne — ce que cherchent la recherche, les emails en
  # texte seul et les comparaisons d'idempotence. Jamais `nil`.
  def internal_note_text
    internal_notes.to_plain_text.strip
  end

  # Texte brut de la note comptable, jamais `nil` (même lecture que la note
  # interne : le corps vide d'un éditeur riche n'est pas une note).
  def accounting_note_text
    accounting_notes.to_plain_text.strip
  end

  def accounting_note?
    accounting_note_text.present?
  end

  # Une facture est-elle attendue sur ce séjour (à fournir OU déjà envoyée) ?
  def invoice_expected?
    invoice_status.in?(INVOICE_STATUSES.keys)
  end

  # Libellé FR du statut de facture. « Non requise » couvre nil et "".
  def invoice_status_label
    INVOICE_STATUSES.fetch(invoice_status, "Non requise")
  end

  # Libellé FR de la catégorie (nil → nil). Présentation légère partagée par les
  # vues admin/public ; le badge stylé vit dans le décorateur.
  def category_label
    CATEGORIES[category]
  end

  # Plateformes de réservation tierces (OTA) connues des Booking legacy.
  OTA_PLATFORMS = %w[airbnb bookingdotcom].freeze

  # Le séjour a-t-il été réservé via Airbnb ou Booking.com ? Le client y a vu et
  # payé son tarif : la page publique ne lui montre alors ni prix d'hébergement
  # ni paiement (Michael, 2026-09-26). Trois signaux, le premier qui répond :
  # le canal d'attribution `ota`, le client fourre-tout d'une OTA, ou un Booking
  # rattaché dont la plateforme est une OTA.
  def ota?
    return @ota if defined?(@ota)

    @ota = source == "ota" ||
           Customer::OTA_CATCH_ALL_EMAILS.value?(customer&.email) ||
           bookables.any? { |b| b.is_a?(Booking) && OTA_PLATFORMS.include?(b.platform) }
  end

  # Même règle que `ota?`, en SQL, pour les traitements en masse
  # (`payments:via_plateforme`).
  scope :ota, lambda {
    via_booking = StayItem.joins("INNER JOIN bookings ON bookings.id = stay_items.bookable_id")
                          .where(bookable_type: "Booking", bookings: { platform: OTA_PLATFORMS, deleted_at: nil })
                          .select(:stay_id)
    via_client = Customer.where(email: Customer::OTA_CATCH_ALL_EMAILS.values).select(:id)
    where(source: "ota").or(where(id: via_booking)).or(where(customer_id: via_client))
  }

  # The concrete reservable objects attached to this stay (Booking, SpaceBooking, …).
  def bookables
    stay_items.includes(:bookable).map(&:bookable).compact
  end

  # Paiements du séjour. Pendant la transition (issue #26), on unit deux sources :
  #   - le lien direct dénormalisé `payments.stay_id` (nouveau, posé par le
  #     Reservations::Builder et par le backfill de migration) ;
  #   - le lien historique via les items Booking (SpaceBooking n'a pas de Payment
  #     direct — son montant vit dans les colonnes *_amount_cents).
  # L'union garantit l'absence de régression tant que tous les Payment ne sont
  # pas encore reliés directement au Stay.
  def payments
    booking_ids = stay_items.where(bookable_type: "Booking").pluck(:bookable_id)
    Payment.where(stay_id: id).or(Payment.where(booking_id: booking_ids))
  end

  # Paiements DIRECTEMENT rattachés au séjour (lien `stay_id`), par opposition au
  # canal booking historique agrégé par `#payments`. Ce sont les seuls que la
  # modale séjour crée et mute (ajout / bascule de statut) — un paiement du canal
  # booking garde son propre écran de gestion.
  def direct_payments
    Payment.where(stay_id: id)
  end

  # --- Montant dû / soldé (epic #55, Phase 1) -----------------------------
  # « Soldé » n'est PAS un 4e statut : c'est simplement le statut `paid`
  # existant (epic #26), exprimé ici en euros via des helpers réutilisables.

  # Montant des Pizza Party rattachées et encore actives (issue #339). Une party
  # remboursée ou annulée chez Tranches de Vie en sort : elle ne se facture plus.
  def party_reservations_amount_cents
    party_reservations.active.sum(:price_cents).to_i
  end

  # Total effectivement encaissé (paiements au statut `paid`).
  def amount_paid_cents
    payments.paid.sum(:amount_cents)
  end

  # Reste dû = total du séjour − encaissé. Peut être négatif en cas de
  # trop-perçu (remboursement à traiter à la main) ; `settled?` le tolère.
  def amount_due_cents
    total_amount_cents.to_i - amount_paid_cents
  end

  # Séjour soldé : au moins un paiement encaissé ET plus rien à devoir. La
  # condition `amount_paid_cents.positive?` préserve le garde-fou « 0 € sans
  # paiement ne bascule pas en soldé par l'effet de bord d'un 0 >= 0 ».
  # Adossé au TOTAL PRÉVU (activités pending incluses) : « tout est couvert, y
  # compris ce qui reste à valider ». Le STATUT de paiement, lui, s'appuie sur
  # l'EXIGIBLE (voir plus bas / `set_payment_status`).
  def settled?
    amount_paid_cents.positive? && amount_due_cents <= 0
  end

  # --- Total prévu vs montant exigible (epic #55, Phase 3) ----------------
  # Deux notions DISTINCTES cohabitent, à ne pas confondre :
  #
  #   • « TOTAL PRÉVU » = `total_amount_cents` = hébergement/espaces + activités
  #     ACTIVES (pending + confirmed). Ce que le séjour coûtera si tout est
  #     validé. Sémantique Phase 1 — `amount_due_cents` et `settled?` s'y adossent
  #     et restent inchangés.
  #
  #   • « EXIGIBLE » (payable now) = ce que le client peut/doit régler MAINTENANT
  #     = total prévu MOINS les activités encore `pending` (pas encore validées
  #     par le porteur, donc non facturables). On l'exprime comme un DELTA du
  #     total prévu — et non recalculé depuis les bookables — pour rester
  #     rigoureusement cohérent avec `total_amount_cents` en toute circonstance
  #     (y compris un séjour dont le total a été posé directement, sans items).
  #
  # `price_cents` d'une activité est CALCULÉ (délègue au barème Pricing) : on
  # somme donc en Ruby (bloc), jamais en SQL — comme `recompute_aggregates!`.

  # Activités en attente de validation — NON exigibles.
  def experiences_pending_amount_cents
    experience_bookings.pending.sum(&:price_cents)
  end

  # Activités validées par le porteur — exigibles.
  def experiences_confirmed_amount_cents
    experience_bookings.confirmed.sum(&:price_cents)
  end

  # Part hébergement/espaces (bookables) = total prévu − activités actives.
  def lodging_and_spaces_amount_cents
    total_amount_cents.to_i -
      experiences_confirmed_amount_cents -
      experiences_pending_amount_cents
  end

  # Assiette EXIGIBLE = hébergement/espaces + activités CONFIRMED
  #                   = total prévu − activités pending.
  # SOUS PRIX IMPOSÉ (epic #81, Phase 3) : l'admin a fixé un montant ferme — il
  # est exigible tel quel, sans déduire les activités pending (sinon un override
  # inférieur au montant des activités en attente rendait le solde négatif et
  # faisait disparaître le bouton « Payer le solde »).
  def payable_amount_cents
    return total_amount_cents.to_i if price_overridden?

    total_amount_cents.to_i - experiences_pending_amount_cents
  end

  # Reste dû EXIGIBLE = assiette exigible − encaissé. Peut être négatif en cas
  # de trop-perçu ; le bouton « Payer le solde » ne s'affiche que s'il est > 0.
  def balance_due_cents
    payable_amount_cents - amount_paid_cents
  end

  # Reste-t-il un solde exigible à encaisser maintenant ?
  def payable_now?
    balance_due_cents.positive?
  end

  # Recompute aggregate dates / amount from the attached items (min arrival,
  # max departure, sum of prices). Booking and SpaceBooking both expose
  # from_date/to_date/price_cents.
  # Recalcule le statut de paiement à partir des paiements encaissés. Il s'adosse
  # à l'EXIGIBLE (`balance_due_cents`) et NON au total prévu : un séjour dont les
  # seules dettes restantes sont des activités `pending` (non validées, donc non
  # facturables) est « paid » dès que l'exigible est couvert (epic #55, Phase 3).
  # Le garde-fou Phase 1 tient toujours : un séjour à 0 € sans paiement reste
  # « pending » (pas de bascule par effet de bord d'un `0 >= 0`).
  # NB : sans activité `pending`, `balance_due_cents == amount_due_cents` — le
  # comportement est donc identique à la Phase 1 pour tous les séjours existants.
  def set_payment_status
    status = if amount_paid_cents.positive? && balance_due_cents <= 0
      "paid"
    elsif amount_paid_cents.positive?
      "partially_paid"
    else
      "pending"
    end

    update(payment_status: status)
  end

  def paid?
    payment_status == "paid"
  end

  # Séjour annulé : un STATUT de dossier (badge rouge, toujours listé), distinct
  # de la suppression. Reconnaît les deux orthographes (cf. `CANCELED_STATUSES`).
  def canceled?
    CANCELED_STATUSES.include?(status)
  end

  # Total des consommations du bar du séjour (Michael, 2026-10-13).
  def bar_amount_cents
    bar_consumptions.sum(:price_cents).to_i
  end

  # Ce qu'un bon cadeau peut payer (Michael, 2026-11-29) : le total du séjour
  # SANS les repas, le bar ni les Pizza Party. Hébergement, salles, camping,
  # activités, draps et services annexes (disc-golf) restent payables.
  def gift_voucher_eligible_cents
    [total_amount_cents.to_i - meal_orders.billable.sum(:price_cents).to_i -
      bar_amount_cents - party_reservations_amount_cents, 0].max
  end

  # Ce qu'un bon peut encore payer MAINTENANT : la part éligible moins les bons
  # déjà utilisés, sans dépasser le reste dû exigible.
  def gift_voucher_redeemable_cents
    restant = gift_voucher_eligible_cents - gift_voucher_redemptions.sum(:amount_cents).to_i
    [[restant, balance_due_cents].min, 0].max
  end

  # Total des services annexes du séjour (Michael, 2026-10-23).
  def service_lines_amount_cents
    service_lines.sum(:amount_cents).to_i
  end

  # Ce qui s'ajoute au total MÊME sous prix imposé : le bar et les services
  # annexes. Un prix imposé fixe le prix négocié du séjour, pas ce qu'on y a
  # ajouté ensuite.
  def amount_beyond_override_cents
    bar_amount_cents + service_lines_amount_cents
  end

  # Le séjour porte-t-il un prix imposé (epic #81, Phase 3) ? Quand oui, le total
  # est FIXÉ par l'admin et court-circuite le devis B2C forfaitaire ; l'exigible
  # (`payable_amount_cents` / `balance_due_cents`) en découle automatiquement,
  # car il se dérive de `total_amount_cents`.
  def price_overridden?
    price_override_cents.present?
  end

  private

  def generate_activity_token
    loop do
      self.activity_selection_token = SecureRandom.urlsafe_base64(20)
      break unless Stay.exists?(activity_selection_token: activity_selection_token)
    end
  end

  # Jeton public général du séjour — support de la page client /sejour/:token.
  # Distinct de `activity_selection_token` (jeton d'usage unique pour le choix
  # des activités), qu'on ne réutilise pas pour ne pas élargir sa portée.
  def generate_token
    return if token.present?

    loop do
      self.token = SecureRandom.urlsafe_base64(20)
      break unless Stay.unscoped.exists?(token: token)
    end
  end

  public

  def recompute_aggregates!
    items = bookables
    arrivals = items.map { |b| b.try(:from_date) }.compact
    departures = items.map { |b| b.try(:to_date) }.compact
    # Le montant agrège désormais les activités réservées (epic #55, Phase 1) :
    # bookables (hébergement/espaces) + activités ACTIVES (hors annulées). Les
    # DATES restent dérivées des SEULS bookables — une activité ne déborde
    # jamais les bornes du calendrier du séjour.
    # Le total agrège : bookables (hébergement/espaces/camping/van via StayItem)
    # + activités ACTIVES + repas (epic #66, Phase 3 — has_many direct, non
    # calendrier). Les repas soft-deleted sont exclus par le default_scope.
    # Prix imposé (epic #81, Phase 3) : s'il est présent, il FIXE le total et
    # court-circuite le devis calculé depuis la composition. Les DATES, elles,
    # restent toujours dérivées des bookables (l'override ne borne que le montant).
    # Le BAR s'ajoute dans les deux cas (Michael, 2026-10-13) : un prix imposé
    # fixe le prix négocié du séjour, pas ce que le groupe a bu sur place. Les
    # services annexes aussi (Michael, 2026-10-23).
    amount = if price_overridden?
      price_override_cents + amount_beyond_override_cents
    else
      items.sum { |b| b.try(:price_cents).to_i } +
        experience_bookings.active.sum(&:price_cents) +
        meal_orders.billable.sum(:price_cents).to_i +
        linen_orders.sum(:price_cents).to_i +
        party_reservations.active.sum(:price_cents).to_i +
        amount_beyond_override_cents
    end
    # Séjour SANS hébergement (epic #66, Phase 2) : les dates viennent des
    # SpaceBooking (Booking ET SpaceBooking exposent from_date/to_date), donc un
    # séjour « espaces seuls » reste daté. On ne réécrit les dates QUE si au moins
    # un bookable en porte — sinon on préserve les dates existantes plutôt que de
    # les écraser à nil (garde-fou : un recompute sur un séjour sans bookable daté
    # ne doit pas effacer arrival/departure).
    attrs = { total_amount_cents: amount }
    if arrivals.any? || departures.any?
      attrs[:arrival_date]   = arrivals.min   if arrivals.any?
      attrs[:departure_date] = departures.max if departures.any?
    else
      # Séjour SANS bookable daté (activités-seules / repas-seuls, issue #80) :
      # dériver les dates de l'élément présent (activité `available_on`, repas
      # `date`) plutôt que d'écraser à nil. Si aucune date dérivable, on préserve
      # les dates existantes (garde-fou historique).
      derived = activity_and_meal_dates
      if derived.any?
        attrs[:arrival_date]   = derived.min
        attrs[:departure_date] = derived.max
      end
    end
    update!(attrs)
  end

  # Dates portées par les éléments NON calendaires du séjour (activités actives
  # via leur créneau, repas via leur date) — pour dater un séjour sans bookable.
  def activity_and_meal_dates
    experience_bookings.active.filter_map { |eb| eb.experience_availability&.available_on } +
      meal_orders.active.filter_map(&:date)
  end
end
