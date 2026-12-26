module Payments
  # Le journal des paiements (`payments/index`) et la fiche d'un paiement
  # (`payments/show`). Ce qui y figure : `Payment.journalable`.
  class PageProps
    STATUSES = {
      "pending" => { kind: "wait", label: "En attente" },
      "paid" => { kind: "ok", label: "Payé" },
      "refunded" => { kind: "off", label: "Remboursé" }
    }.freeze
    # Une réservation d'avant les séjours porte encore son propre état.
    BOOKING_STATUSES = {
      "pending" => { kind: "wait", label: "Non payée" },
      "partially_paid" => { kind: "pre", label: "Payée partiellement" },
      "paid" => { kind: "ok", label: "Payée" }
    }.freeze
    DAY = Arel.sql("COALESCE(payments.paid_on, payments.created_at::date)")
    YEAR = Arel.sql("EXTRACT(YEAR FROM COALESCE(payments.paid_on, payments.created_at::date))::integer")

    def initialize(view:)
      @view = view
    end

    # Une année à la fois, la plus récente d'abord ; une année inconnue y retombe.
    def index(year:)
      counts = Payment.journalable.group(YEAR).count.sort.reverse
      wanted = year.to_i
      current = counts.any? { |known, _| known == wanted } ? wanted : counts.first&.first
      {
        payments: of_year(current).map { |payment| row(payment.decorate) },
        year: current,
        years: counts.map { |known, count| { label: known.to_s, href: view.payments_path(annee: known), current: known == current, count: count } }
      }
    end

    def show(payment)
      payment = payment.decorate
      {
        payment: row(payment).merge(
          created_on: long_date(payment.object.created_at.to_date),
          pay_url: (view.pay_public_payment_url(payment.object) if payment.pending?),
          stripe_session_id: payment.stripe_checkout_session_id.presence,
          stripe_payment_id: payment.stripe_payment_intent_id.presence
        ),
        urls: { index: view.payments_path }
      }
    end

    private

    attr_reader :view

    def of_year(year)
      return Payment.none if year.nil?

      Payment.journalable.where("#{YEAR} = ?", year)
             .includes(:booking, coworking_pack: :customer, stay: [:customer, { stay_items: :bookable }])
             .order(Arel.sql("#{DAY} DESC, payments.created_at DESC"))
    end

    def row(payment)
      {
        id: payment.id,
        url: view.payment_path(payment.object),
        date: (long_date(payment.effective_date) unless payment.date_unknown?),
        date_note: date_note(payment.object),
        method: payment.payment_method,
        amount_cents: payment.amount_cents,
        status: STATUSES[payment.object.status],
        source: source(payment)
      }
    end

    # Ce que le paiement règle. Le séjour d'abord : sa fiche s'ouvre en panneau,
    # et c'est là qu'un paiement se corrige.
    def source(payment)
      stay = payment.stay
      {
        type: stay ? "Séjour" : source_type(payment),
        name: payment.admin_client_label,
        dates: payment.admin_dates_label,
        status: stay ? stay.decorate.payment_status_pill : BOOKING_STATUSES[payment.booking&.object&.payment_status],
        stay: stay.present?,
        url: stay ? view.stay_path(stay) : payment.linked_path
      }
    end

    def source_type(payment)
      return "Coworking" if payment.linked_to_coworking?

      payment.linked_to_booking? ? "Réservation" : "Séjour"
    end

    # Quand la date montrée est celle de l'encaissement, on garde celle de l'encodage.
    def date_note(payment)
      created = long_date(payment.created_at.to_date)
      return "Repris le #{created} de l’ancienne réservation d’espace, qui ne gardait pas la date du paiement" if payment.date_unknown?

      "Encodé le #{created}" if payment.paid_on
    end

    def long_date(date) = view.l(date, format: "%-d %B %Y")
  end
end
