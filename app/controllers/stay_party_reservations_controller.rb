# Rattachement d'une Pizza Party privée de Tranches de Vie à un séjour
# (issue #339), depuis la fiche séjour.
#
# Le rattachement est MANUEL et à sens unique : on lit l'API de Tranches de Vie,
# on n'y écrit jamais. Chaque mutation rejoue `recompute_aggregates!` puis
# `set_payment_status` ; la fiche entière revient à jour (`StaySheetResponse`).
class StayPartyReservationsController < BaseController
  include StaySheetResponse

  before_action :set_stay

  # Les candidates : les parties privées tenues autour des dates du séjour,
  # payées ou non (une party saisie en admin se règle sur place), hors annulées
  # et remboursées. En JSON : la fiche ne les demande qu'au clic, pour ne pas
  # appeler Tranches de Vie à chaque ouverture.
  def index
    @client = TranchesDeVie::Client.new
    @candidates = []
    @error = nil

    if @client.configured?
      begin
        @candidates = sorted_candidates(@client.private_parties(held_on_from: window_start, held_on_to: window_end))
      rescue TranchesDeVie::Client::Error => e
        @error = e.message
      end
    else
      @error = NOT_CONFIGURED
    end

    render json: camelize_props({ error: @error, candidates: @candidates.map { |candidate| candidate_props(candidate) } })
  end

  def create
    service = TranchesDeVie::AttachPartyReservation.new(stay: @stay)

    if service.run(params.require(:external_id), paid_with_stay: paid_with_stay_param)
      respond_with_sheet(@stay, notice: "Pizza Party rattachée au séjour.")
    else
      respond_with_sheet(@stay, alert: service.error_message(default: "Rattachement impossible."))
    end
  end

  # Réglée avec le séjour ou à part : le seul réglage d'une party rattachée.
  def update
    reservation = @stay.party_reservations.find(params[:id])
    service = TranchesDeVie::SetPartyPaidWithStay.new(party_reservation: reservation)

    if service.run(paid_with_stay_param)
      notice = paid_with_stay_param ? "Pizza Party réglée avec le séjour : son paiement Tranches de Vie sort de l'encaissé." : "Pizza Party réglée à part, sur Tranches de Vie."
      respond_with_sheet(@stay, notice: notice)
    else
      respond_with_sheet(@stay, alert: service.error_message(default: "Modification impossible."))
    end
  end

  def destroy
    reservation = @stay.party_reservations.find(params[:id])
    service = TranchesDeVie::DetachPartyReservation.new(party_reservation: reservation)

    if service.run
      respond_with_sheet(@stay, notice: "Pizza Party détachée du séjour.")
    else
      respond_with_sheet(@stay, alert: service.error_message(default: "Détachement impossible."))
    end
  end

  # Synchronisation à la demande des parties de CE séjour : la compta n'a pas à
  # attendre le passage quotidien pour voir un remboursement arriver.
  def sync
    service = TranchesDeVie::SyncPartyReservations.for_stay(@stay)

    if service.run
      respond_with_sheet(@stay, notice: sync_notice(service))
    else
      respond_with_sheet(@stay, alert: service.error_message(default: "Synchronisation impossible."))
    end
  end

  private

  NOT_CONFIGURED = "Connexion à Tranches de Vie non configurée".freeze

  def candidate_props(candidate)
    attrs = candidate.attributes
    attached = PartyReservation.find_by(source: "tranchesdevie", external_id: candidate.external_id)
    held_on = l(attrs[:held_on].to_date, format: "%A %-d %B") if attrs[:held_on].present?
    {
      external_id: candidate.external_id,
      title: [held_on&.upcase_first, attrs[:slot].presence, attrs[:group_name].presence,
              ("#{attrs[:persons]} personnes" if attrs[:persons].to_i.positive?)].compact.join(" · "),
      customer: [candidate.customer_name, candidate.customer_email].compact_blank.join(" · ").presence,
      paid: candidate.paid?,
      amount: helpers.humanized_money_with_symbol(candidate.total_euros),
      attached: (attached.stay_id == @stay.id ? "Déjà rattachée à ce séjour" : "Déjà rattachée au séjour ##{attached.stay_id}" if attached)
    }
  end

  def paid_with_stay_param
    ActiveModel::Type::Boolean.new.cast(params[:paid_with_stay]).present?
  end

  def set_stay
    @stay = Stay.find(params[:stay_id])
  end

  # Fenêtre de recherche : les dates du séjour à un jour près (une party se tient
  # souvent la veille de l'arrivée ou le lendemain du départ). Séjour sans dates :
  # un mois autour d'aujourd'hui, faute de mieux.
  def window_start
    @stay.arrival_date.present? ? @stay.arrival_date - 1 : Date.current - 30
  end

  def window_end
    @stay.departure_date.present? ? @stay.departure_date + 1 : Date.current + 30
  end

  # Les candidates du MÊME CLIENT d'abord : c'est presque toujours la bonne, et
  # la faire chercher dans une liste de dates est du travail pour rien.
  def sorted_candidates(orders)
    mappers = orders.map { |order| TranchesDeVie::OrderMapper.new(order) }.select { |m| m.status == "active" }
    mappers.sort_by { |m| [same_customer?(m) ? 0 : 1, m.attributes[:held_on].to_s] }
  end

  def same_customer?(mapper)
    customer = @stay.customer
    return false unless customer

    emails = [customer.try(:email)].compact.map { |e| e.to_s.downcase }
    phones = [customer.try(:phone), customer.try(:phone_e164)].compact.map { |p| normalise_phone(p) }.reject(&:blank?)

    (mapper.customer_email.present? && emails.include?(mapper.customer_email)) ||
      (mapper.customer_phone.present? && phones.include?(normalise_phone(mapper.customer_phone)))
  end

  def normalise_phone(value)
    value.to_s.gsub(/\D/, "").sub(/\A0+/, "")
  end

  def sync_notice(service)
    return "Aucune Pizza Party active à synchroniser." if service.checked.zero?
    return "#{service.checked} Pizza Party vérifiée#{'s' if service.checked > 1} : aucun changement." if service.changed.zero?

    "#{service.changed} Pizza Party mise#{'s' if service.changed > 1} à jour depuis Tranches de Vie."
  end

  def set_presenters
    @menu_presenter = Components::MenuPresenter.new(
      active_primary: "accounting",
      active_secondary: "payments"
    )
    @home_view = true
  end
end
