# frozen_string_literal: true

module Kitchen
  # Ce qu'il faut au formulaire d'une demande de cuisine, à la saisie comme à la
  # modification : les types proposés, les tarifs du barème (le total se calcule
  # pendant la frappe), les personnes et, en modification, la demande elle-même.
  class OrderFormProps
    def initialize(order:, humans:, helpers:)
      @order = order
      @humans = humans
      @helpers = helpers
    end

    def to_h
      {
        order: (order_values if order.persisted?),
        stay: (StayChoice.new(order.stay, helpers: h).to_h.merge(url: h.stay_path(order.stay)) if order.stay),
        contact_label: order.contact_label.to_s,
        origin: order.origin.presence || "reception",
        history: order.persisted? ? history : [],
        options: { kinds: kinds, moments: choices(MealOrder::MOMENT_LABELS), origins: choices(MealOrder::ORIGIN_LABELS),
                   statuses: h.status_choices(order).map { |label, value| { value: value, label: label } },
                   people: humans.map { |human| { value: human.id.to_s, label: human.name } } },
        cook: cook,
        # Le goûter coché dans la grille d'un « Repas » a son propre tarif, et une
        # journée complète le prix de la formule trio (`Kitchen::GridSubmission`).
        gouter_cents: rate("gouter"),
        trio_cents: rate("trio"),
        delete_text: (order.decorate.delete_confirmation if order.persisted?),
        urls: { submit: order.persisted? ? h.kitchen_order_path(order) : h.kitchen_orders_path,
                board: h.kitchen_orders_path, stay_search: h.stay_search_kitchen_orders_path }
      }
    end

    private

    attr_reader :order, :humans

    def h = @helpers
    def choices(labels) = labels.map { |value, label| { value: value, label: label } }

    # Ce qu'on doit à qui a cuisiné (`Kitchen::CookShare`) : pour la compta, et
    # pour la personne elle-même.
    def cook
      person = order.responsible_human
      share = CookShare.new(order)
      return if !order.persisted? || person.nil? || !(share.applies? || share.imposed?)
      return unless h.section_readable?(:accounting) || h.current_user&.linked_human == person

      statement = order.carrier_statement
      { person: person.name, fee_cents: order.carrier_statement_line&.fee_cents || share.fee_cents, how: how(share), state: cook_state(statement),
        statement_url: (h.finance_carrier_statement_path(statement) if statement && h.section_readable?(:accounting)) }
    end

    def how(share)
      return "Montant convenu." if share.imposed?

      "#{CookShare.percent} % de #{h.humanized_money_with_symbol(order.price)}, moins " \
        "#{h.humanized_money_with_symbol(Money.new(share.consumables_cents, 'EUR'))} de consommables."
    end

    def cook_state(statement)
      return "Réglé le #{I18n.l(order.cook_settled_on, format: '%-d %B %Y')}, avant les relevés" if order.cook_settled_on
      return "Sur un relevé #{statement.status_label.downcase}" if statement

      order.past? ? "À mettre sur un relevé" : "Dû une fois le repas servi"
    end

    def rate(kind) = Pricing::Catalog.meal_per_person_cents(kind)

    # Les types que la cuisine propose, plus celui de la demande s'il ne l'est
    # plus : on ne perd pas une valeur en rouvrant la fiche.
    def kinds
      MealOrder::KIND_LABELS.filter_map do |kind, label|
        { value: kind, label: label, rate_cents: rate(kind) } if Kitchen::Config.enabled_kinds.include?(kind) || kind == order.kind
      end
    end

    def order_values
      { kind: order.kind, moment: order.moment.to_s, date: order.date&.iso8601.to_s, people: order.people.to_s,
        unit_price_cents: order.unit_price_cents, responsible_human_id: order.responsible_human_id.to_s,
        notes: order.notes.to_s, status: order.status, cancellation_reason: order.cancellation_reason.to_s }
    end

    # Le tableau de Malau ne gardait aucune trace des changements pris par
    # téléphone : c'est ce qui avait fait diverger sa note et Claudy.
    def history
      h.kitchen_history_entries(order).map do |entry|
        { at: "#{I18n.l(entry[:at].to_date, format: '%-d %B %Y')} à #{ShortHour.call(entry[:at].strftime("%H:%M"))}", author: entry[:author],
          created: entry[:event] == "create", changes: entry[:event] == "create" ? [] : entry[:changes] }
      end
    end
  end
end
