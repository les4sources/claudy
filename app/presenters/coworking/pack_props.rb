module Coworking
  # Les packs de coworking vus par l'équipe : la liste, la fiche d'un pack et le
  # formulaire de vente (`coworking_packs/index`, `show`, `new`).
  class PackProps
    PAYMENT_STATUSES = {
      "paid" => { kind: "ok", label: "Payé" },
      "pending" => { kind: "wait", label: "Paiement en attente" },
      "unpaid" => { kind: "todo", label: "Non payé" }
    }.freeze
    PAYMENT_METHODS = [["card", "Carte"], ["bank_transfer", "Virement"], ["cash", "Liquide"]].freeze

    def initialize(view:)
      @view = view
    end

    def index(packs)
      { packs: packs.map { |pack| summary(pack).merge(url: view.coworking_pack_path(pack)) },
        new_url: view.new_coworking_pack_path }
    end

    def show(pack)
      {
        pack: summary(pack).merge(can_book: pack.credits_left? && !pack.expired?),
        reservations: pack.coworking_reservations.ordered.map { |reservation| reservation_row(pack, reservation) },
        daily_capacity: CoworkingReservation::DAILY_CAPACITY,
        voucher: voucher(pack),
        urls: { index: view.coworking_packs_path, customer: view.customer_path(pack.customer), destroy: view.coworking_pack_path(pack),
                reserve: view.coworking_pack_coworking_reservations_path(pack) }
      }
    end

    def new
      {
        customers: Customer.order(:first_name, :last_name, :email).map { |customer| { value: customer.id.to_s, label: customer.display_name.to_s } },
        packs: CoworkingPack::DAYS_OPTIONS.map do |days|
          { value: days.to_s, label: "#{days_label(days)}, #{GiftVoucher.amount_label(Pricing::Catalog.coworking_pack_cents(days))}" }
        end,
        payment_methods: PAYMENT_METHODS.map { |value, label| { value: value, label: label } },
        urls: { submit: view.coworking_packs_path, index: view.coworking_packs_path }
      }
    end

    private

    attr_reader :view

    def summary(pack)
      {
        id: pack.id,
        client: pack.customer.display_name,
        name: days_label(pack.days_total),
        price_cents: pack.price_cents,
        days_total: pack.days_total,
        # Compté en mémoire : la liste précharge les journées et les paiements.
        days_remaining: pack.days_total - pack.coworking_reservations.size,
        expires_on: long_date(pack.expires_at.to_date),
        expired: pack.expired?,
        payment: PAYMENT_STATUSES.fetch(pack.payment_status)
      }
    end

    def reservation_row(pack, reservation)
      { id: reservation.id, date: view.l(reservation.date, format: "%A %-d %B %Y").upcase_first,
        taken: CoworkingReservation.count_on(reservation.date),
        url: view.coworking_pack_coworking_reservation_path(pack, reservation) }
    end

    # Payer avec un bon cadeau (Michael, 2026-11-29, lot 2).
    def voucher(pack)
      {
        redemptions: pack.gift_voucher_redemptions.includes(:gift_voucher).ordered.map do |redemption|
          { id: redemption.id, code: redemption.gift_voucher.code, amount: redemption.amount_label,
            voucher_url: view.gift_voucher_path(redemption.gift_voucher),
            cancel_url: view.coworking_pack_gift_voucher_redemption_path(pack, redemption) }
        end,
        payable_cents: pack.gift_voucher_redeemable_cents,
        url: view.coworking_pack_gift_voucher_redemptions_path(pack)
      }
    end

    def days_label(days) = "#{days} journée#{'s' if days > 1}"
    def long_date(date) = view.l(date, format: "%-d %B %Y")
  end
end
